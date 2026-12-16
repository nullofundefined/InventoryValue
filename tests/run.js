// Runs tests/run.lua under fengari for machines without a Lua interpreter:
//   NODE_PATH=./node_modules node tests/run.js   (from the addon folder, after npm install fengari)
// Provides ReadAddonFile to Lua, which fengari's io library cannot do itself.
const fs = require("fs");
const path = require("path");
const { lua, lauxlib, lualib, to_luastring } = require("fengari");

const projectRoot = path.resolve(__dirname, "..");

const luaState = lauxlib.luaL_newstate();
lualib.luaL_openlibs(luaState);

lua.lua_pushjsfunction(luaState, (state) => {
    const relativePath = lua.lua_tojsstring(state, 1);
    const contents = fs.readFileSync(path.join(projectRoot, relativePath), "utf8");
    lua.lua_pushstring(state, to_luastring(contents));
    return 1;
});
lua.lua_setglobal(luaState, to_luastring("ReadAddonFile"));

const testSource = fs.readFileSync(path.join(__dirname, "run.lua"), "utf8");
if (lauxlib.luaL_dostring(luaState, to_luastring(testSource)) !== lua.LUA_OK) {
    console.error(lua.lua_tojsstring(luaState, -1));
    process.exit(1);
}
