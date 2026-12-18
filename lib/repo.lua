--- Helpers shared by the backend hooks.
local M = {}

--- Splits a tool name such as "github.com/grafana/grafonnet" into its parts.
--- Only github.com is supported for now.
--- @param tool string
--- @return string host, string org, string repo
function M.parse_tool(tool)
    if not tool or tool == "" then
        error("Tool name cannot be empty")
    end
    local host, org, repo = tool:match("^([^/]+)/([^/]+)/([^/]+)$")
    if not host then
        error("Tool must look like github.com/<org>/<repo>, got: " .. tool)
    end
    if host ~= "github.com" then
        error("Only github.com is supported for now, got host: " .. host)
    end
    repo = repo:gsub("%.git$", "")
    return host, org, repo
end

--- Validates the `name` option, which becomes a directory name in the shared link directory.
--- @param name string|nil
--- @return string|nil
function M.check_name(name)
    if name == nil or name == "" then
        return nil
    end
    if name:find("/", 1, true) or name:find("\\", 1, true) or name == "." or name == ".." then
        error("Option 'name' must be a plain directory name, got: " .. name)
    end
    return name
end

--- Validates a hex pin option such as `commit` or `sha256` and returns it lowercased.
--- @param value string|nil
--- @param label string
--- @param min_len integer
--- @param max_len integer
--- @return string|nil
function M.check_hex(value, label, min_len, max_len)
    if value == nil or value == "" then
        return nil
    end
    value = value:lower()
    if not value:match("^%x+$") or #value < min_len or #value > max_len then
        error(("Option '%s' must be %d-%d hex characters, got: %s"):format(label, min_len, max_len, value))
    end
    return value
end

--- The directory every library is linked into, and that JSONNET_PATH points at.
--- mise keeps only the first JSONNET_PATH when several tools set it, so all libraries share this one
--- path. It sits next to mise's `installs/` directory: <data>/installs/<tool>/<version> -> <data>/jsonnet-bundler.
--- @param install_path string
--- @return string
function M.shared_dir(install_path)
    local data = install_path:match("^(.*)[/\\]installs[/\\][^/\\]+[/\\][^/\\]+[/\\]?$")
    if not data then
        error("Cannot find mise's data directory from install path: " .. install_path)
    end
    return require("file").join_path(data, "jsonnet-bundler")
end

--- Points <shared>/<host>/<org>/<repo> (and <shared>/<alias>) at this installation, replacing older links.
--- @param install_path string
--- @param host string
--- @param org string
--- @param name string
--- @param alias string|nil
--- @return string shared The shared directory
function M.link(install_path, host, org, name, alias)
    local file = require("file")
    local shared = M.shared_dir(install_path)
    local target = file.join_path(install_path, host, org, name)

    local function point(link)
        file.mkdir((link:match("^(.*)[/\\][^/\\]+$")))
        -- file.stat looks at the link itself, so this also finds dangling links.
        if file.stat(link) then
            file.remove(link)
        end
        file.symlink(target, link)
    end

    point(file.join_path(shared, host, org, name))
    if alias then
        point(file.join_path(shared, alias))
    end
    return shared
end

return M
