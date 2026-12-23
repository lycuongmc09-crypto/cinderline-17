local IS_WIN = package.config:sub(1, 1) == "\\"
local DBG = IS_WIN and "C:/Users/Admin/AppData/Local/Temp/opencode/cl17_debug.log" or "cl17_debug.log"
local function dbg(...) local f = io.open(DBG, "a"); if f then f:write(string.format("[%s] ", tostring(os.clock())), ..., "\n"); f:close() end end
dbg("main.lua loaded; args=" .. table.concat(arg or {}, "|"))
local isDiag = false
for _, a in ipairs(arg or {}) do if a == "--diag" then isDiag = true end end
if isDiag then
    for _, n in ipairs({"src.util","src.assets","src.audio","src.gfx","src.fx","src.camera","src.meshgen","src.physics","src.world","src.story","src.player","src.weapons","src.tether","src.props","src.enemies","src.ui","src.cinematics","src.zones.zone1","src.title_scene","src.game"}) do
        dbg("requiring " .. n)
        local ok, res = pcall(require, n)
        dbg("  result " .. tostring(ok) .. " " .. tostring(ok and type(res) or res))
    end
    function love.load() dbg("diag love.load"); love.event.quit() end
    return
end
function love.errorhandler(msg)
    dbg("LOVE ERROR: " .. tostring(msg) .. "\n" .. debug.traceback())
    return function() return 1 end
end
local Game = require("src.game")
dbg("game required")
local Smoke = require("src.smoke")
dbg("smoke required")
function love.load(args)
    dbg("love.load start")
    Game:load(args)
    dbg("game loaded")
    Smoke.init(Game, args)
    dbg("smoke init done")
end
local trace = false
for _, a in ipairs(arg or {}) do if a == "--trace" then trace = true end end
function love.update(dt)
    if trace then dbg("U begin dt=" .. tostring(dt)) end
    Game:update(dt)
    Smoke.update(Game, dt)
    if trace then dbg("U end") end
end
function love.draw()
    if trace then dbg("D begin") end
    Game:draw()
    if trace then dbg("D end") end
end
function love.keypressed(key, scancode, isrepeat) Game:keypressed(key, scancode, isrepeat) end
function love.mousepressed(x, y, button, istouch, presses) Game:mousepressed(x, y, button, istouch) end
function love.mousereleased(x, y, button, istouch, presses) Game:mousereleased(x, y, button, istouch) end
function love.mousemoved(x, y, dx, dy, istouch) Game:mousemoved(x, y, dx, dy, istouch) end
function love.wheelmoved(x, y) Game:wheelmoved(x, y) end
