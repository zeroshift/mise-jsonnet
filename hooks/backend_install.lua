--- Downloads the tag archive of a GitHub repository into the install path.
--- Layout: <install_path>/<host>/<org>/<repo>, linked into the shared directory (see lib/repo.lua).
--- Optional `commit` and `sha256` options pin what the tag must resolve to; see the README.
--- Documentation: https://mise.jdx.dev/backend-plugin-development.html#backendinstall
--- @param ctx BackendInstallCtx Context for the requested backend tool installation
--- @return table Empty table on success
function PLUGIN:BackendInstall(ctx)
    local http = require("http")
    local json = require("json")
    local file = require("file")
    local archiver = require("archiver")
    local checksum = require("checksum")
    local repo = require("repo")

    local host, org, name = repo.parse_tool(ctx.tool)
    if not ctx.version or ctx.version == "" then
        error("Version cannot be empty")
    end
    local options = ctx.options or {}
    local alias = repo.check_name(options.name)
    local want_commit = repo.check_hex(options.commit, "commit", 7, 40)
    local want_sha256 = repo.check_hex(options.sha256, "sha256", 64, 64)

    -- Tags may or may not carry a leading "v"; try the common form first.
    local archive = file.join_path(ctx.download_path, name .. ".tar.gz")
    local tag
    local last_err
    for _, candidate in ipairs({ "v" .. ctx.version, ctx.version }) do
        local url = "https://" .. host .. "/" .. org .. "/" .. name .. "/archive/refs/tags/" .. candidate .. ".tar.gz"
        local ok, err = http.try_download_file({ url = url }, archive)
        if ok then
            tag = candidate
            break
        end
        last_err = err
    end
    if not tag then
        error("Could not download " .. ctx.tool .. "@" .. ctx.version .. ": " .. tostring(last_err))
    end

    -- Verify before extracting anything.
    local digest = checksum.digest(archive, "sha256")
    if want_sha256 and digest ~= want_sha256 then
        error(
            (
                "sha256 mismatch for %s@%s: expected %s, got %s (GitHub does not promise byte-stable archives; "
                .. "prefer the `commit` option)"
            ):format(ctx.tool, ctx.version, want_sha256, digest)
        )
    end

    -- The commit the tag points at today. Only a failure to ask is tolerated, and only when nothing is pinned.
    local headers = { ["Accept"] = "application/vnd.github+json" }
    local token = os.getenv("GITHUB_TOKEN")
    if token and token ~= "" then
        headers["Authorization"] = "Bearer " .. token
    end
    local commit
    local ok, resp = pcall(http.get, {
        url = "https://api.github.com/repos/" .. org .. "/" .. name .. "/commits/" .. tag,
        headers = headers,
    })
    if ok and resp.status_code == 200 then
        commit = json.decode(resp.body).sha
    end
    if want_commit then
        if not commit then
            error("Could not resolve the commit of tag " .. tag .. " to check the `commit` option for " .. ctx.tool)
        end
        if commit:sub(1, #want_commit) ~= want_commit then
            error(
                ("commit mismatch for %s@%s: expected %s, tag %s now points at %s"):format(
                    ctx.tool,
                    ctx.version,
                    want_commit,
                    tag,
                    commit
                )
            )
        end
    end
    print(("jsonnet-bundler: %s@%s commit=%s sha256=%s"):format(ctx.tool, ctx.version, commit or "unknown", digest))

    archiver.decompress(archive, file.join_path(ctx.install_path, host, org, name), { strip_components = 1 })
    repo.link(ctx.install_path, host, org, name, alias)

    return {}
end
