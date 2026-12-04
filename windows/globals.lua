local function Utils()
    local self = {}

    ---@type ac.StateSim
    Sim = ac.getSim()

    ---@type ac.StateCar?
    FocusedCar = ac.getCar(Sim.focusedCar)

    ---@type ac.StateCarPhysics?
    FocusedCarPhysics = ac.getCarPhysics(Sim.focusedCar)

    self.numSegments = 64

    --Sun angle dependant modifier
    self.lightBrightness = 0.1
    --Interpolated like lightBrightness but is not dependant on sun angle
    self.lightSwitchMod = 0
    self.lightSwitchModLerp = .1

    ---Class for drawing gauges
    local function Draw()
        local draw = {}

        draw.startup = {
            -- calibratingTime = 1,
            -- calibratingWait = 2,
            -- calibratingCurrentTime = -1,
            -- calibratingStage = 0, -- 0-delayed, 1-calibrate1, 2-wait, 3-calibrate2, 4-finished
            -- calibratingMod = 0,
            -- Startup animation
            ongoing = true,
            -- Duration for startup stages
            startupStageLenght = .75,
            -- Current stage time
            startupCurrentTime = 0,
            -- Modifiers for each startup stage
            startupModifiers = { 0, 0, 0, 0, 0 },
            -- Current stage
            startupStage = 1,
        }

        draw.startup.startupCurrentTime = draw.startup.startupStageLenght

        function draw._handleStartup(dt)
            -- If player is in setup screen
            if Sim.cameraMode == ac.CameraMode.Start then return end

            -- if draw.startup.calibratingStage < 4 then
            --     draw.startup.calibratingCurrentTime = draw.startup.calibratingCurrentTime + dt
            --     if draw.startup.calibratingStage == 0 then
            --         if draw.startup.calibratingCurrentTime >= 0 then
            --             draw.startup.calibratingCurrentTime = 0
            --             draw.startup.calibratingStage = 1
            --         end
            --     elseif draw.startup.calibratingStage == 1 then
            --         draw.startup.calibratingMod = draw.startup.calibratingCurrentTime / draw.startup.calibratingTime
            --         if draw.startup.calibratingCurrentTime / draw.startup.calibratingTime >= 1 then
            --             draw.startup.calibratingCurrentTime = 0
            --             draw.startup.calibratingStage = 2
            --         end
            --     elseif draw.startup.calibratingStage == 2 then
            --         if draw.startup.calibratingCurrentTime / draw.startup.calibratingWait >= 1 then
            --             draw.startup.calibratingCurrentTime = 0
            --             draw.startup.calibratingStage = 3
            --         end
            --     elseif draw.startup.calibratingStage == 3 then
            --         draw.startup.calibratingMod = 1 - draw.startup.calibratingCurrentTime / draw.startup.calibratingTime
            --         if draw.startup.calibratingCurrentTime / draw.startup.calibratingTime >= 1 then
            --             draw.startup.calibratingCurrentTime = 0
            --             draw.startup.calibratingStage = 4
            --         end
            --     end
            -- end

            if draw.startup.startupStage <= #draw.startup.startupModifiers and draw.startup.startupCurrentTime > 0 then
                draw.startup.startupCurrentTime = draw.startup.startupCurrentTime - dt

                draw.startup.startupModifiers[draw.startup.startupStage] = 1 -
                    (draw.startup.startupCurrentTime / draw.startup.startupStageLenght)

                draw.startup.startupModifiers[draw.startup.startupStage] = math.clamp(
                    draw.startup.startupModifiers[draw.startup.startupStage], 0, 1)
            else
                if draw.startup.startupStage <= #draw.startup.startupModifiers then
                    draw.startup.startupStage = draw.startup.startupStage + 1
                    draw.startup.startupCurrentTime = draw.startup.startupStageLenght
                end
            end

            if draw.startup.startupStage > #draw.startup.startupModifiers
            then
                draw.startup.ongoing = false
            end
        end

        function draw.GetPosRadial(angle, radius)
            return vec2(
                math.sin(math.rad(angle)),
                math.cos(math.rad(angle))
            ) * radius
        end

        --- Yes I know these are comepletely unnessecary  lmao

        ---Draws a circular gauge background
        ---@param center vec2 Gauge cente
        ---@param radius number Background radius
        ---@param color rgbm Background color
        function draw.RoundBackground(center, radius, color)
            ui.drawCircleFilled(
                center,
                radius,
                color,
                self.numSegments
            )
        end

        ---Draws a rectangular gauge background with rounded edges
        ---@param p1 vec2|number Gauge center
        ---@param p2 vec2|number Background radius
        ---@param color rgbm Background color
        ---@param rounding? number
        ---@param roundingFlags? ui.CornerFlags
        function draw.RectBackground(p1, p2, color, rounding, roundingFlags)
            if rounding == nil then rounding = 0 end
            if roundingFlags == nil then roundingFlags = ui.CornerFlags.All end
            ui.drawRectFilled(
                p1,
                p2,
                color,
                rounding,
                roundingFlags
            )
        end

        ---Draws an arc from `begin` degrees to `begin + span` degrees
        ---
        ---Used mainly for needles
        ---@param center number|vec2 Gauge center
        ---@param begin number Arc beginning in degrees
        ---@param span number Arc span in degrees
        ---@param radius number Arc radius
        ---@param pinLen {[1]:number, [2]:number } Length of pins, [1]=Begin, [2]=End
        ---@param width number Arc stroke width
        ---@param color rgbm Arc color
        ---@param rounded? boolean Should ends be rounded, defualt `true`
        function draw.DrawArc(

            center,
            begin,
            span,
            radius,
            pinLen,
            width,
            color,
            rounded
        )
            if rounded == nil then rounded = true end

            -- Pin round
            local pos = vec2(
                math.cos(math.rad(begin + 90)),
                math.sin(math.rad(begin + 90))
            ) * (radius - pinLen[1]) + center

            if rounded then
                ui.drawCircleFilled(
                    pos,
                    width / 2,
                    color,
                    self.numSegments
                )
            end

            -- Pin
            if (pinLen[1] ~= 0) then
                ui.pathLineTo(
                    pos
                )
            end


            -- Arc
            ui.pathArcTo(
                center,
                radius,
                math.rad(begin + 90),
                math.rad(begin + span + 90),
                self.numSegments
            )
            -- Pin
            pos = vec2(
                math.cos(math.rad(begin + span + 90)),
                math.sin(math.rad(begin + span + 90))
            ) * (radius - pinLen[2]) + center

            if (pinLen[2] ~= 0) then
                ui.pathLineTo(
                    pos
                )
            end

            ui.pathStroke(color, false, width)

            -- Pin round
            if rounded then
                ui.drawCircleFilled(
                    pos,
                    width / 2,
                    color,
                    self.numSegments
                )
            end

            ----
        end

        ---Draws dwrite text lol
        ---@param position vec2|number
        ---@param text string
        ---@param size integer
        ---@param color rgbm
        ---@param center? vec2 Offset for the text
        function draw.DrawText(
            position,
            text,
            size,
            color,
            center
        )
            local textSize = ui.measureDWriteText(text, size)

            if center == nil then
                center = textSize / 2
            else
                center = center * textSize
            end

            ui.dwriteDrawText(
                text,
                size,
                position - center,
                color
            )
        end

        ---Creates a radial gradient for gauges
        ---
        ---Rendered only once at startup
        ---### PERFORMANCE!!!!!!!1!!1111
        ---@param resolution number
        ---@param width number
        ---@param name? string Name for the gradient
        ---@param scale? number
        ---@return ui.ExtraCanvas
        function draw.RadialGradient(
            resolution,
            width,
            name,
            scale
        )
            if scale == nil then scale = 1 end
            resolution = resolution * scale
            local gradientCanvas = ui.ExtraCanvas(
                resolution,
                1,
                render.AntialiasingMode.none,
                render.TextureFormat.R32G32B32A32.UInt
            )

            gradientCanvas:updateWithShader({
                values = {
                    circleColor = rgbm(1, 1, 1, 1),
                    innerRadius = .5 - width * scale / resolution / 2,
                    outerRadius = 0.5
                },
                shader = [[
                float4 main(PS_IN pin) {
                    float dist = distance(pin.Tex, float2(0.5, 0.5));
                    float gradientAlpha = smoothstep(innerRadius, outerRadius, dist);
                    float circleMask = 1.0 - smoothstep(0.5, 0.5, dist);
                    float finalAlpha = circleColor.a * gradientAlpha * circleMask;

                    return float4(circleColor.rgb * finalAlpha, finalAlpha);
                }
            ]]
            })

            if name ~= nil then
                gradientCanvas:setName(name ..
                    " (" .. math.round(gradientCanvas:memoryFootprint() / 1024 / 1024, 0) .. "MB)")
            end

            return gradientCanvas
        end

        ---Creates a gradient for gauges
        ---
        ---Rendered only once at startup
        ---@param resolution vec2|number
        ---@param name? string Name for the gradient
        ---@return ui.ExtraCanvas
        function draw.HorizontalGradient(
            resolution,
            name
        )
            local gradientCanvas = ui.ExtraCanvas(
                resolution,
                1,
                render.AntialiasingMode.none,
                render.TextureFormat.R32G32B32A32.UInt
            )

            gradientCanvas:updateWithShader({
                values = {
                    color = rgbm(1, 1, 1, 1),
                    fadeStart = 0,
                    fadeEnd = 1
                },
                shader = [[
                float4 main(PS_IN pin) {
                    float dist = distance(pin.Tex, float2(0.5, 0.5));
                    float gradientAlpha = smoothstep(fadeStart, fadeEnd, pin.Tex.y);
                    float mask = smoothstep(fadeStart, fadeEnd, pin.Tex.y);
                    float finalAlpha = color.a * gradientAlpha * mask;

                    return float4(color.rgb, finalAlpha);
                }
            ]]
            })

            if name ~= nil then
                gradientCanvas:setName(name ..
                    " (" .. math.round(gradientCanvas:memoryFootprint() / 1024 / 1024, 0) .. "MB)")
            end

            return gradientCanvas
        end

        ---Creates a gradient for gauges
        ---
        ---Rendered only once at startup
        ---@param resolution integer|vec2
        ---@param name? string Name for the gradient
        ---@return ui.ExtraCanvas
        function draw.VerticalGradient(
            resolution,
            name
        )
            local gradientCanvas = ui.ExtraCanvas(
                resolution,
                1,
                render.AntialiasingMode.none,
                render.TextureFormat.R8G8B8A8.UNorm
            )

            gradientCanvas:updateWithShader({
                values = {
                    color = rgbm(1, 1, 1, 1),
                    fadeStart = 0,
                    fadeEnd = 1
                },
                shader = [[
                float4 main(PS_IN pin) {
                    float dist = distance(pin.Tex, float2(0.5, 0.5));
                    float gradientAlpha = smoothstep(fadeStart, fadeEnd, pin.Tex.x);
                    float mask = smoothstep(fadeStart, fadeEnd, pin.Tex.x);
                    float finalAlpha = color.a * gradientAlpha * mask;

                    return float4(color.rgb, finalAlpha);
                }
            ]]
            })
            if name ~= nil then
                gradientCanvas:setName(name ..
                    " (" .. math.round(gradientCanvas:memoryFootprint() / 1024 / 1024, 0) .. "MB)")
            end

            return gradientCanvas
        end

        ---comment
        ---@param resolution integer|vec2
        ---@param name string
        ---@param callback fun()
        function draw.CreateExtraCanvas(resolution, name, callback)
            local canvas = ui.ExtraCanvas(
                resolution,
                4,
                render.AntialiasingMode.None
            )
            canvas:update(function(dt)
                callback()
            end)

            if name ~= nil then
                canvas:setName(name ..
                    " (" .. math.round(canvas:memoryFootprint() / 1024 / 1024, 0) .. "MB)")
            end
            return canvas
        end

        ---comment
        ---@param c1 rgbm
        ---@param c2 rgbm
        ---@param mix number
        ---@return rgbm
        function draw.LerpToColor(c1, c2, mix)
            local c3 = rgbm(
                math.lerp(c1.r, c2.r, mix),
                math.lerp(c1.g, c2.g, mix),
                math.lerp(c1.b, c2.b, mix),
                math.lerp(c1.mult, c2.mult, mix)
            )
            return c3
        end

        return draw
    end

    self.draw = Draw()

    self.draw.horizontalGradient = self.draw.HorizontalGradient(512, "Horizontal Gradient")
    self.draw.verticalGradient = self.draw.VerticalGradient(512, "Vertical Gradient")

    function self.update(dt)
        self.draw._handleStartup(dt)

        ac.debug("Starup stages", self.draw.startup.startupModifiers)
        -- ac.debug("Calibration stage", self.draw.startup.calibratingStage)

        local sunAngle = ac.getSunAngle()
        ac.debug("Sun Angle", sunAngle)

        local modifierWindow = .2
        local sunBrightnessMod = math.clamp(1 - (sunAngle / 96.5), 0, modifierWindow) / modifierWindow
        ac.debug("Sun Angle modifier", sunBrightnessMod)

        if FocusedCar.headlightsActive or FocusedCar.highBeams then
            self.lightSwitchMod = math.lerp(self.lightSwitchMod, 1, self.lightSwitchModLerp)
            self.lightBrightness = math.lerp(self.lightBrightness, 1, self.lightSwitchModLerp)
        else
            self.lightBrightness = math.lerp(self.lightBrightness, sunBrightnessMod, self.lightSwitchModLerp)
            self.lightSwitchMod = math.lerp(self.lightSwitchMod, 10 ^ -10, self.lightSwitchModLerp)
        end
        ac.debug("Light Switch modifier", self.lightSwitchMod)
    end

    return self
end

Globals = Utils()

return Globals
