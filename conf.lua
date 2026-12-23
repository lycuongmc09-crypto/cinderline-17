function love.conf(t)
    t.identity = "cinderline17"
    t.version = "11.5"
    t.console = false
    t.window.title = "CINDERLINE 17"
    t.window.width = 1280
    t.window.height = 720
    t.window.resizable = false
    t.window.vsync = 1
    t.window.msaa = 0
    t.window.highdpi = false
    t.modules.physics = false
    t.modules.joystick = false
    t.modules.video = false
    t.modules.touch = false
    t.modules.thread = true
end
