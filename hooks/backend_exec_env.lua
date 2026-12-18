--- Makes installed libraries importable by jsonnet through JSONNET_PATH.
---
--- mise keeps only the first JSONNET_PATH when several tools set it, so every library shares one directory
--- of links. Each activation points this library's links at the version this project uses, and the result
--- is not cached so that switching between projects re-points them.
--- Documentation: https://mise.jdx.dev/backend-plugin-development.html#backendexecenv
--- @param ctx BackendExecEnvCtx Context for the installed backend tool
--- @return {env_vars: table[], cacheable: boolean} Table containing list of environment variable definitions
function PLUGIN:BackendExecEnv(ctx)
    local repo = require("repo")
    local host, org, name = repo.parse_tool(ctx.tool)
    local alias = repo.check_name(ctx.options and ctx.options.name)
    local shared = repo.link(ctx.install_path, host, org, name, alias)
    return {
        env_vars = {
            { key = "JSONNET_PATH", value = shared },
        },
        cacheable = false,
    }
end
