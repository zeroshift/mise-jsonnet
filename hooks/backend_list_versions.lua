--- Lists the git tags of a GitHub repository as versions, oldest first.
--- Documentation: https://mise.jdx.dev/backend-plugin-development.html#backendlistversions
--- @param ctx BackendListVersionsCtx Context for the requested backend tool
--- @return {versions: string[]} Table containing list of available versions
function PLUGIN:BackendListVersions(ctx)
    local http = require("http")
    local json = require("json")
    local repo = require("repo")

    local _, org, name = repo.parse_tool(ctx.tool)

    local headers = { ["Accept"] = "application/vnd.github+json" }
    local token = os.getenv("GITHUB_TOKEN")
    if token and token ~= "" then
        headers["Authorization"] = "Bearer " .. token
    end

    -- The API lists newest first, so collect everything and reverse at the end.
    local newest_first = {}
    --- @type string|nil
    local url = "https://api.github.com/repos/" .. org .. "/" .. name .. "/tags?per_page=100"
    while url do
        local resp = http.get({ url = url, headers = headers })
        if resp.status_code ~= 200 then
            error("GitHub returned status " .. resp.status_code .. " for " .. url)
        end
        for _, tag in ipairs(json.decode(resp.body)) do
            -- Strip only the leading "v"; the rest of the tag is opaque.
            table.insert(newest_first, (tag.name:gsub("^v", "")))
        end
        local link = resp.headers["link"]
        url = link and link:match('<([^>]+)>%s*;%s*rel="next"') or nil
    end

    if #newest_first == 0 then
        error("No tags found for " .. ctx.tool)
    end

    local versions = {}
    for i = #newest_first, 1, -1 do
        table.insert(versions, newest_first[i])
    end
    return { versions = versions }
end
