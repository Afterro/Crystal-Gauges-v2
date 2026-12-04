if FocusedCar == nil then
    ac.debug("ERROR", "No player found in tacho")
    return
end

local function Tacho()
    local self = {}

    -- Values updated often or car dependant
    -- Value needle ratio over the whole gauge range
    local gaugeValueRatio = .5
    -- currentRPM after interpolation
    local currentRPM = 0
    -- Max value for this gauge
    local maxValue = math.ceil(FocusedCar.rpmLimiter / 1000) * 1000
    local maxBoost = 0
    local minBoost = 0
    -- Max display value
    local gaugeMaxDisplayValue = math.ceil(FocusedCar.rpmLimiter / 1000)
    if FocusedCar.rpmLimiter % 1000 >= 500 or FocusedCar.rpmLimiter % 1000 == 0 then
        maxValue = maxValue + 1000
        gaugeMaxDisplayValue = gaugeMaxDisplayValue + 1
    end
    local softLimitRatio = 0

    self.settings = {
        radius = 100,
        backgroundColor = rgbm(0, 0, 0, .25),
        frostedBackground = false,
        classicLook = false,
        revMatchPoints = true,
        valueRange = {
            begin = 0,
            span = 270
        },
        value = {
            enabled = true,
            color = rgbm(1, 1, 1, 1),
            pinLengths = { 5, 32 },
            width = 3,
            offset = 0,
            background = {
                enabled = true,
                color = rgbm(0, 0, 0, .25),
                pinLengths = { 0, 0 },
                offset = 0,
                width = 3
            },
            highlight = {
                enabled = true,
                color = rgbm(.45, .2, .7, 1),
                offset = -3,
                width = 3
            },
            gradient = {
                enabled = true,
                offset = 2,
                width = 48,
                assetScale = 5.12,
                color = rgbm(.5, .25, .75, 1)
            }
        },
        redline = {
            soft = {
                enabled = true,
                rpms = 750,
                color = rgbm(.75, 0, 0, 1),
                pinLengths = { 5, 0 },
                offset = 0,
                width = 3
            },
            hard = {
                enabled = true,
                color = rgbm(.5, 0, 0, 1),
                pinLengths = { 5, 5 },
                offset = -3,
                width = 3
            }
        },
        revNumbers = {
            enabled = true,
            color = rgbm(1, 1, 1, 1),
            size = 14,
            offset = 16
        },
        boost = {
            enabled = true,
            color = rgbm(1, 1, 1, 1),
            negativeBoostWarning = true,
            negativeBoostWarningColor = rgbm(1, 0, 0, 1),
            begin = -45 / 2,
            span = -45,
            offset = 3 / 2,
            width = 3,
            pinLengths = { -3, 0 },
            background = {
                enabled = true,
                color = rgbm(0, 0, 0, .25),
                pinLengths = { 0, 0 },
                width = 3
            },
        },
        fuel = {
            enabled = true,
            color = rgbm(1, 1, 1, 1),
            lowColor = rgbm(1, 1, 0, 1),
            lowThreshold = .25,
            begin = 45,
            span = 45,
            offset = 10,
            width = 3,
            pinLengths = { -3, 0 },
            background = {
                enabled = true,
                color = rgbm(0, 0, 0, .25),
                pinLengths = { -3, 0 },
                width = 3
            },
        }
    }

    local startupStages = {}

    local windowSize = vec2()
    local windowCenter = vec2()
    local draw = Globals.draw

    self.gradientCanvas = draw.RadialGradient(
        self.settings.radius,
        self.settings.value.gradient.width,
        "Tacho Gradient",
        self.settings.value.gradient.assetScale
    )

    self.revNumbersCanvasScale = 2
    self.revNumbersCanvas = nil
    self.fuelBackgroundArc = nil
    self.boostBackgroundArc = nil
    self.gearsCanvas = nil

    local function GenerateGearsCanvas(width)
        local totalGears = FocusedCar.gearCount + 2
        local totalHeight = width * totalGears
        self.gearsCanvas = draw.CreateExtraCanvas(vec2(width, totalHeight), "Gears Canvas",
            function()
                ui.pushDWriteFont(ui.DWriteFont("Varien", "assets/fonts/Varien.ttf")
                    :weight(ui.DWriteFont.Weight.Regular)
                )
                for i = 0, totalGears - 1, 1 do
                    local gear = stringify(i - 1)
                    if i == 1 then
                        gear = "N"
                    else
                        if i == 0 then gear = "R" end
                    end

                    local gearTextSize = width

                    local textSize = ui.measureDWriteText(gear, gearTextSize)
                    local gearPos = vec2(width / 2, totalHeight - width - width * i + textSize.y / 3)

                    ui.dwriteDrawText(
                        gear,
                        gearTextSize,
                        gearPos - textSize / 2,
                        rgbm(1, 1, 1, 1)
                    )
                end
                ui.popDWriteFont()
            end)
    end

    local lastGearOffset = 0
    local function DrawSpeedAndGear(dt)
        local textColor = rgbm(1, 1, 1, Globals.lightBrightness * startupStages[4])
        local speedUnit = "KM/H"
        if FocusedCar.prefersImperialUnits then
            speedUnit = "MPH"
        end
        draw.DrawText(
            windowCenter + vec2(0, -50) * math.clamp(startupStages[4] + .75, 0, 1),
            speedUnit,
            9,
            textColor
        )
        local barColor = rgbm(1, 1, 1, Globals.lightBrightness * startupStages[3])
        local speedTextSize = 44

        local speed = math.round(FocusedCar.poweredWheelsSpeed)
        if FocusedCar.prefersImperialUnits then
            speed = math.round(FocusedCar.poweredWheelsSpeed / 1.6)
        end

        draw.DrawText(
            windowCenter + vec2(0, -24) * math.clamp(startupStages[4] + .75, 0, 1),
            stringify(speed),
            speedTextSize,
            textColor
        )


        ui.drawEllipseFilled(
            windowCenter + vec2(0, 5),
            vec2(32 * startupStages[3], 1),
            barColor,
            Globals.numSegments
        )

        local gearPos = windowCenter + vec2(0, 26) * math.clamp(startupStages[4] + .75, 0, 1)


        local gearFontSize = 34
        local totalGears = FocusedCar.gearCount + 2 -- Reverse and neutral
        local targetOffset = gearFontSize * (FocusedCar.engagedGear + 1)
        local currentOffset = math.applyLag(lastGearOffset, targetOffset, .5, dt)
        lastGearOffset = currentOffset
        ac.debug("dt", dt)

        if self.gearsCanvas == nil then
            GenerateGearsCanvas(gearFontSize)
        end

        ui.beginPremultipliedAlphaTexture()
        ui.beginTextureShade(self.gearsCanvas)

        ui.drawRectFilled(gearPos - gearFontSize / 2 - vec2(0, gearFontSize / 10),
            gearPos + gearFontSize / 2 + vec2(0, gearFontSize / 10),
            rgbm(1, 1, 1, 1) * startupStages[4])

        ui.endTextureShade(
            gearPos - gearFontSize / 2 - vec2(0, gearFontSize * (totalGears - 1)) +
            vec2(0, currentOffset),
            gearPos + gearFontSize / 2 +
            vec2(0, currentOffset),
            false)
        ui.endPremultipliedAlphaTexture()

        if ! (Globals.draw.startup.startupStage >= 2 and Globals.draw.startup.startupStage <= 4) then return end
        local badgeSize = 72
        ui.drawImage("content/cars/" .. ac.getCarID(FocusedCar.index) .. "/ui/badge.png",
            windowCenter - badgeSize / 2,
            windowCenter + badgeSize / 2,
            rgbm(1, 1, 1, startupStages[2] - startupStages[4]))
    end

    -- TODO:
    -- Move to a dedicated app
    local function DrawIndicators()
        local backgroundColor = rgbm(0, 0, 0, .1 * startupStages[5] * Globals.lightBrightness)
        local indicatorsRadius = 110
        local indicatorsSize = 5

        -- High beams indicator
        local lightsPos = draw.GetPosRadial(0, indicatorsRadius * math.clamp(startupStages[5] + .75, 0, 1))
        local lightsColor = rgbm(0, .25, 1, .75 * startupStages[5])

        ui.drawCircleFilled(
            windowCenter + lightsPos,
            indicatorsSize,
            backgroundColor
        )
        if FocusedCar.highBeams then
            ui.drawCircleFilled(
                windowCenter + lightsPos,
                indicatorsSize,
                lightsColor
            )
        end

        -- ui.drawIcon(ui.Icons.Bulb, windowCenter + lightsPos - indicatorsSize / 2,
        --     windowCenter + lightsPos + indicatorsSize / 2, rgbm(1, 1, 1, 1))

        -- Left turn indicator
        local lightsPos = draw.GetPosRadial(-7, indicatorsRadius * math.clamp(startupStages[5] + .75, 0, 1))
        local turningColor = rgbm(0, 1, 0, .75 * startupStages[5])

        ui.drawCircleFilled(
            windowCenter + lightsPos,
            indicatorsSize,
            backgroundColor
        )
        if FocusedCar.turningLeftLights and FocusedCar.turningLightsActivePhase then
            ui.drawCircleFilled(
                windowCenter + lightsPos,
                indicatorsSize,
                turningColor
            )
        end

        -- Right turn indicator
        local lightsPos = draw.GetPosRadial(7, indicatorsRadius * math.clamp(startupStages[5] + .75, 0, 1))

        ui.drawCircleFilled(
            windowCenter + lightsPos,
            indicatorsSize,
            backgroundColor
        )
        if FocusedCar.turningRightLights and FocusedCar.turningLightsActivePhase then
            ui.drawCircleFilled(
                windowCenter + lightsPos,
                indicatorsSize,
                turningColor
            )
        end

        -- Fuel indicator
        local lightsPos = draw.GetPosRadial(14, indicatorsRadius * math.clamp(startupStages[5] + .75, 0, 1))
        local fuelColor = self.settings.fuel.color
        if FocusedCar.fuel / FocusedCar.maxFuel <= self.settings.fuel.lowThreshold then
            fuelColor = self.settings.fuel.lowColor
        end

        ui.drawCircleFilled(
            windowCenter + lightsPos,
            indicatorsSize,
            backgroundColor
        )
        if FocusedCar.fuel / FocusedCar.maxFuel <= self.settings.fuel.lowThreshold then
            ui.drawCircleFilled(
                windowCenter + lightsPos,
                indicatorsSize,
                fuelColor * rgbm(1, 1, 1, startupStages[5])
            )
        end

        -- Handbrake indicator
        local lightsPos = draw.GetPosRadial(-14, indicatorsRadius * math.clamp(startupStages[5] + .75, 0, 1))
        local brakeColor = rgbm(1, 0, 0, .75 * startupStages[5])

        ui.drawCircleFilled(
            windowCenter + lightsPos,
            indicatorsSize,
            backgroundColor
        )
        if FocusedCar.handbrake > 0 then
            ui.drawCircleFilled(
                windowCenter + lightsPos,
                indicatorsSize,
                brakeColor
            )
        end
    end

    local function DrawMileage()
        ui.pushDWriteFont(ui.DWriteFont("Comfortaa Light", "assets/fonts/Comfortaa-VariableFont_wght.ttf")
            :weight(600)
            :stretch(ui.DWriteFont.Stretch.Expanded)
        )

        -- Decimal to the last digit for easier handling
        local mileage = FocusedCar.distanceDrivenTotalKm * 10
        if FocusedCar.prefersImperialUnits then
            mileage = mileage * 1.6
        end

        mileage               = math.round(mileage)
        local mileageStr      = string.format("%07d", mileage)
        local spaces          = 7

        local position        = vec2(
            0, 55
        )

        local fontSize        = 12

        local gap             = 2

        local stageColorMod   = rgbm(1, 1, 1, startupStages[5])
        local odoColor        = rgbm(1, 1, 1, Globals.lightBrightness) * stageColorMod
        local odoColorDecimal = self.settings.value.highlight.color * rgbm(1, 1, 1, Globals.lightBrightness) *
            stageColorMod


        local halfFont     = fontSize / 2
        local totalNumStep = halfFont + gap
        local centerOffset = totalNumStep * ((spaces - 1) / 2)

        local rectSize     = vec2((centerOffset + halfFont) * 2, fontSize)
        -- Bacakground
        ui.drawRectFilled(
            windowCenter - rectSize / 2 + position * math.clamp(startupStages[5] + .75, 0, 1),
            windowCenter + rectSize / 2 + vec2(0, 2) + position * math.clamp(startupStages[5] + .75, 0, 1),
            rgbm(0, 0, 0, .125) * rgbm(1, 1, 1, Globals.lightBrightness) * stageColorMod,
            5
        )

        local zeroes         = true
        local zeroesAlphaMod = rgbm(1, 1, 1, .25)

        for i = 1, spaces, 1 do
            local num = string.sub(mileageStr, i, i)
            if num == "" then num = "0" end

            local finalColor = odoColor
            if i == spaces then finalColor = odoColorDecimal end
            if num ~= "0" then zeroes = false end -- End of trailing zeroes
            if zeroes then finalColor = finalColor * zeroesAlphaMod end

            local offset = vec2((totalNumStep * (i - 1)) - centerOffset, 0)

            -- Text
            draw.DrawText(
                windowCenter + position * math.clamp(startupStages[5] + .75, 0, 1) + offset,
                num,
                fontSize,
                finalColor
            )
        end
        ui.popDWriteFont()
    end

    local function UpdateBoostCanvas()
        if self.boostBackgroundArc == nil then
            self.boostBackgroundArc = draw.CreateExtraCanvas(windowSize * 2, "Boost background arc", function()
                self.boostBackgroundArc = draw.DrawArc(
                    windowCenter * 2,
                    self.settings.boost.begin,
                    self.settings.boost.span,
                    (self.settings.radius + self.settings.boost.offset) * 2,
                    { self.settings.boost.background.pinLengths[1] * 2, self.settings.boost.background.pinLengths[2] * 2 },
                    self.settings.boost.background.width * 2,
                    rgbm(1, 1, 1, 1)
                )
            end)
            return -- No need to update the canvas
        end
        self.boostBackgroundArc:clear():update(function()
            self.boostBackgroundArc = draw.DrawArc(
                windowCenter * 2,
                self.settings.boost.begin,
                self.settings.boost.span,
                (self.settings.radius + self.settings.boost.offset) * 2,
                { self.settings.boost.background.pinLengths[1] * 2, self.settings.boost.background.pinLengths[2] * 2 },
                self.settings.boost.background.width * 2,
                rgbm(1, 1, 1, 1)
            )
        end)
    end

    local function DrawBoost()
        if FocusedCar.turboCount < 1 then return end
        local boostBegin = self.settings.boost.begin
        local boostSpan = self.settings.boost.span

        local currentBoost = FocusedCar.turboBoost
        if currentBoost > maxBoost then maxBoost = currentBoost end
        if currentBoost < minBoost then minBoost = currentBoost end
        if math.abs(currentBoost) < .00001 then currentBoost = 0 end
        local totalBoostRange = maxBoost + math.abs(minBoost)

        ac.debug("boost", { current = currentBoost, min = minBoost, max = maxBoost })

        -- Background
        if self.boostBackgroundArc == nil then
            UpdateBoostCanvas()
        end

        ui.beginPremultipliedAlphaTexture()
        ui.beginTextureShade(self.boostBackgroundArc)
        ui.drawRectFilled(0, windowSize, self.settings.boost.background.color * startupStages[2])
        ui.endTextureShade(0, windowSize)
        ui.endPremultipliedAlphaTexture()

        local boostColor = self.settings.value.color
        if self.settings.boost.negativeBoostWarning and currentBoost < 0 then
            boostColor = draw.LerpToColor(boostColor, self.settings.boost.negativeBoostWarningColor,
                currentBoost / minBoost)
        end

        -- Value Needle
        draw.DrawArc(
            windowCenter,
            boostBegin + boostSpan * (math.abs(minBoost) / totalBoostRange),
            boostSpan * (currentBoost / totalBoostRange) * startupStages[4],
            (self.settings.radius + self.settings.boost.offset),
            self.settings.boost.pinLengths,
            self.settings.boost.width,
            boostColor * math.clamp(Globals.lightBrightness, .25, 1) *
            rgbm(1, 1, 1, startupStages[3])
        )
    end

    local function UpdateFuelCanvas()
        if self.fuelBackgroundArc == nil then
            self.fuelBackgroundArc = draw.CreateExtraCanvas(
                windowSize,
                "Fuel background arc",
                function()
                    draw.DrawArc(
                        windowCenter,
                        self.settings.fuel.begin,
                        self.settings.fuel.span,
                        self.settings.radius + self.settings.fuel.offset,
                        self.settings.fuel.pinLengths,
                        self.settings.fuel.width,
                        rgbm(1, 1, 1, 1),
                        true)
                end
            )
            return -- No need to update the canvas
        end
        self.fuelBackgroundArc:clear():update(function()
            draw.DrawArc(
                windowCenter,
                self.settings.fuel.begin,
                self.settings.fuel.span,
                self.settings.radius + self.settings.fuel.offset,
                self.settings.fuel.pinLengths,
                self.settings.fuel.width,
                rgbm(1, 1, 1, 1),
                true)
        end)
    end

    local function DrawFuel()
        local fuelBegin = self.settings.fuel.begin
        local fuelSpan = self.settings.fuel.span
        local radius = (self.settings.radius + self.settings.fuel.offset) * startupStages[1]
        local fuelRatio = FocusedCar.fuel / FocusedCar.maxFuel

        -- Background
        if self.fuelBackgroundArc == nil then
            UpdateFuelCanvas()
        end

        ui.beginPremultipliedAlphaTexture()
        ui.beginTextureShade(self.fuelBackgroundArc)
        ui.drawRectFilled(0, windowSize, self.settings.fuel.background.color * rgbm(1, 1, 1, startupStages[2]))
        ui.endTextureShade(0, windowSize)
        ui.endPremultipliedAlphaTexture()

        local fuelColor = self.settings.fuel.color
        if FocusedCar.fuel / FocusedCar.maxFuel <= self.settings.fuel.lowThreshold then
            fuelColor = self.settings.fuel.lowColor
        end
        -- Value Needle
        draw.DrawArc(
            windowCenter,
            fuelBegin,
            fuelSpan * fuelRatio * startupStages[4],
            radius,
            self.settings.fuel.pinLengths,
            self.settings.fuel.width,
            fuelColor * math.clamp(Globals.lightBrightness, .25, 1) *
            rgbm(1, 1, 1, startupStages[3])
        )
    end

    local function RevMatchPoints()
        if not self.settings.revMatchPoints then
            return
        end

        local displayRange = 2500

        local pos = vec2()
        local perfectRPM = 0

        for i = 0, FocusedCar.gearCount - 1, 1 do
            pos = vec2()

            perfectRPM = (FocusedCar.poweredWheelsSpeed * FocusedCarPhysics.gearRatios[i + 2] * FocusedCarPhysics.finalRatio * 1000) /
                (math.pi * FocusedCar.wheels[0].tyreRadius * 2 * 60)

            if FocusedCar.engagedGear == i + 1 and FocusedCar.clutch > .25 and math.abs(currentRPM - perfectRPM) < 250 then goto continue end
            if math.abs(currentRPM - perfectRPM) > displayRange then goto continue end
            if perfectRPM > FocusedCar.rpmLimiter then goto continue end

            pos = windowCenter +
                draw.GetPosRadial(
                    -self.settings.valueRange.begin -
                    self.settings.valueRange.span * (perfectRPM / (gaugeMaxDisplayValue * 1000)),
                    self.settings.radius)
            ui.drawCircleFilled(pos, 3,
                rgbm(1, 1, 1, 1 - math.clamp(math.abs(currentRPM - perfectRPM), 0, displayRange) / displayRange) *
                (1 - FocusedCar.clutch) * Globals.lightSwitchMod)
            ::continue::
        end
    end

    local function DrawStylizedNeedle()
        if self.settings.value.highlight.enabled then
            local highlightColor = draw.LerpToColor(self.settings.value.highlight.color, rgbm(.65, 0, 0, 1),
                softLimitRatio) * Globals.lightSwitchMod
            -- Value Highlight
            draw.DrawArc(
                windowCenter,
                self.settings.valueRange.begin,
                self.settings.valueRange.span * gaugeValueRatio * startupStages[4],
                self.settings.radius + self.settings.value.highlight.width / 2 +
                self.settings.value.highlight.offset * Globals.lightSwitchMod,
                { 0, 0 },
                self.settings.value.highlight.width,
                highlightColor,
                false
            )
        end

        if self.settings.value.enabled then
            -- Value Needle
            draw.DrawArc(
                windowCenter,
                self.settings.valueRange.begin,
                self.settings.valueRange.span * gaugeValueRatio * startupStages[4],
                self.settings.radius + self.settings.value.width / 2 + self.settings.value.offset,
                { self.settings.value.pinLengths[1] * startupStages[4] *
                Globals.lightSwitchMod, self.settings.value.pinLengths[2] * startupStages[4] *
                Globals.lightSwitchMod },
                self.settings.value.width,
                self.settings.value.color * math.clamp(Globals.lightBrightness, .75, 1) *
                rgbm(1, 1, 1, startupStages[3])
            )
        end
    end

    local function DrawClassicNeedle()
        if not self.settings.value.enabled then
            return
        end

        local color = draw.LerpToColor(self.settings.value.color, rgbm(.85, 0, 0, 1), softLimitRatio) *
            startupStages[5] *
            Globals.lightSwitchMod

        ui.beginPremultipliedAlphaTexture()
        ui.beginTextureShade(self.gradientCanvas)

        ui.pathLineTo(
            windowCenter
        )
        ui.pathLineTo(
            windowCenter +
            draw.GetPosRadial(-self.settings.valueRange.begin - self.settings.valueRange.span * gaugeValueRatio,
                (self.settings.radius + self.settings.value.offset) * Globals.lightSwitchMod)
        )
        ui.pathStroke(color, false, self.settings.value.width)
        ui.endTextureShade(windowCenter - self.settings.radius, windowCenter + self.settings.radius)
        ui.endPremultipliedAlphaTexture()
    end

    local function UpdateRevNumsCanvas()
        self.revNumbersCanvas = draw.CreateExtraCanvas(windowSize * self.revNumbersCanvasScale, "Rev Numbers",
            function()
                ui.pushDWriteFont(
                    ui.DWriteFont("Comfortaa Light", "assets/fonts/Comfortaa-VariableFont_wght.ttf")
                    :weight(600)
                    :style(ui.DWriteFont.Style.Italic)
                )

                local step = 1
                if gaugeMaxDisplayValue % 10 == 0 then
                    step = gaugeMaxDisplayValue / 10
                end

                for i = 0, gaugeMaxDisplayValue, step do
                    local pos = vec2(
                            math.cos(math.rad(90 + self.settings.valueRange.begin +
                                (self.settings.valueRange.span / gaugeMaxDisplayValue) *
                                i)),
                            math.sin(math.rad(90 + self.settings.valueRange.begin +
                                (self.settings.valueRange.span / gaugeMaxDisplayValue) *
                                i))
                        ) * (self.settings.radius - self.settings.revNumbers.offset) * self.revNumbersCanvasScale +
                        windowCenter * self.revNumbersCanvasScale

                    draw.DrawText(pos, stringify(i), self.settings.revNumbers.size * self.revNumbersCanvasScale,
                        self.settings.revNumbers.color)
                end

                ui.popDWriteFont()
            end)
    end

    local function DrawGauge(dt)
        draw.RoundBackground(
            windowCenter,
            self.settings.radius * startupStages[1],
            self.settings.backgroundColor * rgbm(1, 1, 1, startupStages[1])
        )
        ui.pushDWriteFont(
            "Varien:assets/fonts/Varien.ttf;Weight=400;Style=Regular")

        DrawIndicators()
        DrawSpeedAndGear(dt)
        -- DrawMileage()

        if self.settings.boost.enabled then
            DrawBoost()
        end
        if self.settings.fuel.enabled then
            DrawFuel()
        end

        -- Range background
        if self.settings.value.background.enabled then
            draw.DrawArc(
                windowCenter,
                self.settings.valueRange.begin,
                self.settings.valueRange.span * startupStages[2],
                (self.settings.radius + self.settings.value.background.offset + self.settings.value.background.width / 2) *
                startupStages[1],
                { self.settings.value.background.pinLengths[1] * startupStages[1], self.settings.value.background
                .pinLengths
                [2] *
                startupStages[2] },
                self.settings.value.background.width,
                self.settings.value.background.color *
                rgbm(1, 1, 1, startupStages[1] * math.clamp(Globals.lightBrightness, .25, 1))
            )
        end

        local hardRedlineOffset = self.settings.redline.hard.offset * Globals.lightSwitchMod

        -- hard redline
        if self.settings.redline.hard.enabled then
            draw.DrawArc(
                windowCenter,
                self.settings.valueRange.begin + self.settings.valueRange.span,
                -self.settings.valueRange.span * ((maxValue - FocusedCar.rpmLimiter) / maxValue) *
                startupStages[4],
                self.settings.radius + self.settings.redline.hard.width / 2 + hardRedlineOffset,
                { self.settings.redline.hard.pinLengths[1] * startupStages[4], self.settings.redline.hard.pinLengths[2] *
                startupStages[5] },
                self.settings.redline.hard.width,
                self.settings.redline.hard.color * rgbm(1, 1, 1, Globals.lightBrightness * startupStages[3])
            )
        end

        -- Soft redline
        if self.settings.redline.soft.enabled then
            draw.DrawArc(
                windowCenter,
                self.settings.valueRange.begin + self.settings.valueRange.span,
                -self.settings.valueRange.span *
                (maxValue - FocusedCar.rpmLimiter + self.settings.redline.soft.rpms) / maxValue *
                startupStages[4] * Globals.lightSwitchMod,
                self.settings.radius + self.settings.redline.soft.width / 2 + self.settings.redline.soft.offset,
                { self.settings.redline.soft.pinLengths[1] * startupStages[4] * Globals.lightSwitchMod, self.settings
                .redline.soft.pinLengths[2] *
                startupStages[4] * Globals.lightSwitchMod },
                self.settings.redline.soft.width,
                self.settings.redline.soft.color * rgbm(1, 1, 1, Globals.lightSwitchMod * startupStages[3])
            )
        end

        -- Value Gradient
        if not self.settings.classicLook and self.settings.value.gradient.enabled and Globals.lightSwitchMod > 0.01 then
            local gradientColor = draw.LerpToColor(self.settings.value.gradient.color, rgbm(.85, 0, 0, 1), softLimitRatio) *
                startupStages[5] *
                Globals.lightSwitchMod

            ui.beginPremultipliedAlphaTexture()
            ui.beginTextureShade(self.gradientCanvas)
            draw.DrawArc(
                windowCenter,
                self.settings.valueRange.begin,
                self.settings.valueRange.span * gaugeValueRatio,
                (self.settings.radius - self.settings.value.gradient.offset) / 2,
                { 0, 0 },
                self.settings.radius - self.settings.value.gradient.offset,
                gradientColor,
                false
            )
            ui.endTextureShade(
            -- Account for outside padding
                windowSize.x / 2 - self.settings.radius + self.settings.value.gradient.offset,
                windowSize.y - (windowSize.y / 2 - self.settings.radius + self.settings.value.gradient.offset)
            )
            ui.endPremultipliedAlphaTexture()
        end


        if self.settings.revNumbers.enabled then
            if self.revNumbersCanvas == nil then
                UpdateRevNumsCanvas()
            end
            ui.beginPremultipliedAlphaTexture()
            ui.beginTextureShade(self.revNumbersCanvas)
            ui.drawRectFilled(0, windowSize, self.settings.revNumbers.color * startupStages[3] * Globals.lightBrightness)
            ui.endTextureShade(0, windowSize)
            ui.endPremultipliedAlphaTexture()
        end

        if self.settings.classicLook then
            DrawClassicNeedle()
        else
            DrawStylizedNeedle()
        end


        ui.popDWriteFont()

        RevMatchPoints()
    end

    local function updateValues(dt)
        windowSize = ui.windowSize()
        windowCenter = windowSize / 2

        currentRPM = FocusedCar.rpm
        gaugeValueRatio = currentRPM / maxValue
        -- if draw.startup.calibratingStage < 4 then
        --     gaugeValueRatio = draw.startup.calibratingMod
        -- end
        softLimitRatio = (currentRPM - FocusedCar.rpmLimiter + self.settings.redline.soft.rpms) /
            self.settings.redline.soft.rpms
        softLimitRatio = math.clamp(softLimitRatio, 0, 1)
    end

    function self.window(dt)
        startupStages = {
            Globals.draw.startup.startupModifiers[1],
            Globals.draw.startup.startupModifiers[2],
            Globals.draw.startup.startupModifiers[3],
            Globals.draw.startup.startupModifiers[4],
            Globals.draw.startup.startupModifiers[5]
        }

        if not self.settings.frostedBackground then
            ui.forceSimplifiedComposition(true) -- Gets rid of the blurry background
        end
        updateValues(dt)

        if ui.windowHovered() then
            ui.drawRect(vec2(0, 0),
                windowSize,
                rgbm(1, 1, 1, 1),
                0,
                ui.CornerFlags.All,
                1
            )
        end

        DrawGauge(dt)

        ui.drawIcon(ui.Icons.Bulb, windowSize - 24, windowSize,
            rgbm(1, 0, 0, 1 - Globals.lightBrightness))

        ac.setWindowSizeConstraints(
            "tacho",
            self.settings.radius * 3,
            self.settings.radius * 3
        )
    end

    function self.settingsWindow(dt)
        ui.tabBar("tachoSettings", function()
            ui.tabItem("General", function()
                local changed = false
                self.settings.radius = ui.slider("##radius", self.settings.radius, 64, 256, 'Radius: %.0fpx')
                if ui.itemEdited() then
                    UpdateRevNumsCanvas()
                end
                ui.newLine()
                self.settings.valueRange.begin = ui.slider("##from", self.settings.valueRange.begin, -180, 180,
                    'From: %.0fdeg')
                if ui.itemEdited() then
                    changed = true
                end
                self.settings.valueRange.span = ui.slider("##span", self.settings.valueRange.span, -360, 360,
                    'Span: %.0fdeg')
                if ui.itemEdited() then
                    changed = true
                end

                if changed then
                    UpdateRevNumsCanvas()
                end

                ui.newLine()

                ui.colorButton("Background color", self.settings.backgroundColor,
                    bit.bor(ui.ColorPickerFlags.PickerHueBar, ui.ColorPickerFlags.AlphaPreviewHalf,
                        ui.ColorPickerFlags.Float, ui.ColorPickerFlags.AlphaBar))
                ui.sameLine()
                ui.text("Background color (click)")
                if ui.checkbox("Frosted background", self.settings.frostedBackground) then
                    self.settings.frostedBackground = not self.settings.frostedBackground
                end
                if (ui.itemHovered()) then
                    ui.tooltip(function()
                        ui.text("Can cause the gradient to look rather bad")
                    end)
                end
                if ui.checkbox("Classic look", self.settings.classicLook) then
                    self.settings.classicLook = not self.settings.classicLook
                end
                if (ui.itemHovered()) then
                    ui.tooltip(function()
                        ui.text("Very much work in progress")
                    end)
                end
                if ui.checkbox("Rev match points", self.settings.revMatchPoints) then
                    self.settings.revMatchPoints = not self.settings.revMatchPoints
                end
                if (ui.itemHovered()) then
                    ui.tooltip(function()
                        ui.text("Customization in future updates")
                    end)
                end
            end)
            ui.tabItem("Current value", function()
                ui.tabBar("tachoValue", function()
                    ui.tabItem("Needle", function()
                        if ui.checkbox("Enabled", self.settings.value.enabled) then
                            self.settings.value.enabled = not self.settings.value.enabled
                        end
                        if not self.settings.value.enabled then return end
                        ui.header("General")
                        self.settings.value.width = ui.slider("##width", self.settings.value.width, 1,
                            16,
                            'Width: %.0fpx')
                        self.settings.value.offset = ui.slider("##offset", self.settings.value.offset,
                            -self.settings.radius, self.settings.radius,
                            'Offset: %.0fpx')
                        ui.treeNode("Pins",
                            function()
                                self.settings.value.pinLengths[1] = ui.slider("##pin1",
                                    self.settings.value.pinLengths[1],
                                    -self.settings.radius, self.settings.radius,
                                    'Begin pin: %.0fpx')
                                self.settings.value.pinLengths[2] = ui.slider("##pin2",
                                    self.settings.value.pinLengths[2],
                                    -self.settings.radius, self.settings.radius,
                                    'End pin: %.0fpx')
                            end)

                        ui.colorButton("Color", self.settings.value.color,
                            bit.bor(ui.ColorPickerFlags.PickerHueBar, ui.ColorPickerFlags.AlphaPreviewHalf,
                                ui.ColorPickerFlags.Float, ui.ColorPickerFlags.AlphaBar))
                        ui.sameLine()
                        ui.text("Color (click)")
                    end)
                    ui.tabItem("Background", function()
                        if ui.checkbox("Enabled", self.settings.value.background.enabled) then
                            self.settings.value.background.enabled = not self.settings.value.background.enabled
                        end
                        if not self.settings.value.background.enabled then return end
                        self.settings.value.background.width = ui.slider("##width", self.settings.value.background.width,
                            1, 16,
                            'Width: %.0fpx')
                        self.settings.value.background.offset = ui.slider("##offset",
                            self.settings.value.background.offset,
                            -self.settings.radius, self.settings.radius,
                            'Offset: %.0fpx')
                        ui.treeNode("Pins###pinsBackground",
                            function()
                                self.settings.value.background.pinLengths[1] = ui.slider("##pin1",
                                    self.settings.value.background.pinLengths[1],
                                    -self.settings.radius, self.settings.radius,
                                    'Begin pin: %.0fpx')
                                self.settings.value.background.pinLengths[2] = ui.slider("##pin2",
                                    self.settings.value.background.pinLengths[2],
                                    -self.settings.radius, self.settings.radius,
                                    'End pin: %.0fpx')
                            end)
                        ui.colorButton("Color", self.settings.value.background.color,
                            bit.bor(ui.ColorPickerFlags.PickerHueBar, ui.ColorPickerFlags.AlphaPreviewHalf,
                                ui.ColorPickerFlags.Float, ui.ColorPickerFlags.AlphaBar))
                        ui.sameLine()
                        ui.text("Color (click)")
                    end)
                    ui.tabItem("Highlight", function()
                        if ui.checkbox("Enabled", self.settings.value.highlight.enabled) then
                            self.settings.value.highlight.enabled = not self.settings.value.highlight.enabled
                        end
                        if not self.settings.value.highlight.enabled then return end
                        self.settings.value.highlight.width = ui.slider("##width",
                            self.settings.value.highlight.width,
                            1, 16,
                            'Width: %.0fpx')

                        self.settings.value.highlight.offset = ui.slider("##offset", self.settings.value.highlight
                            .offset,
                            -self.settings.radius, self.settings.radius,
                            'Offset: %.0fpx')

                        ui.colorButton("Color", self.settings.value.highlight.color,
                            bit.bor(ui.ColorPickerFlags.PickerHueBar, ui.ColorPickerFlags.AlphaPreviewHalf,
                                ui.ColorPickerFlags.Float, ui.ColorPickerFlags.AlphaBar))
                        ui.sameLine()
                        ui.text("Color (click)")
                    end)
                    ui.tabItem("Gradient", function()
                        if ui.checkbox("Enabled", self.settings.value.gradient.enabled) then
                            self.settings.value.gradient.enabled = not self.settings.value.gradient.enabled
                        end
                        if not self.settings.value.gradient.enabled then return end
                        local widthChanged = false
                        self.settings.value.gradient.width, widthChanged = ui.slider("##width",
                            self.settings.value.gradient.width,
                            1, self.settings.radius,
                            'Width: %.0fpx')
                        self.settings.value.gradient.offset = ui.slider("##offset", self.settings.value.gradient
                            .offset,
                            -self.settings.radius, self.settings.radius,
                            'Offset: %.0fpx')
                        if widthChanged then
                            self.gradientCanvas = draw.RadialGradient(
                                self.settings.radius,
                                self.settings.value.gradient.width,
                                "Tacho Gradient",
                                self.settings.value.gradient.assetScale
                            )
                        end

                        ui.colorButton("Color", self.settings.value.gradient.color,
                            bit.bor(ui.ColorPickerFlags.PickerHueBar, ui.ColorPickerFlags.AlphaPreviewHalf,
                                ui.ColorPickerFlags.Float))
                        if ui.itemEdited() then
                            self.gradientCanvas = draw.RadialGradient(
                                self.settings.radius,
                                self.settings.value.gradient.width,
                                "Tacho Gradient",
                                self.settings.value.gradient.assetScale
                            )
                        end
                        ui.sameLine()
                        ui.text("Color (click)")
                    end)
                end)
            end)
            ui.tabItem("Redline", function()
                ui.tabBar("RedlineSettings", function()
                    ui.tabItem("Soft", function()
                        if ui.checkbox("Enabled", self.settings.redline.soft.enabled) then
                            self.settings.redline.soft.enabled = not self.settings.redline.soft.enabled
                        end
                        if not self.settings.redline.soft.enabled then return end
                        ui.colorButton("Color", self.settings.redline.soft.color,
                            bit.bor(ui.ColorPickerFlags.PickerHueBar, ui.ColorPickerFlags.AlphaPreviewHalf,
                                ui.ColorPickerFlags.Float, ui.ColorPickerFlags.AlphaBar))
                        ui.sameLine()
                        ui.text("Color (click)")

                        self.settings.redline.soft.rpms = ui.slider("##RPMs", self.settings.redline.soft.rpms / 1000,
                            0, FocusedCar.rpmLimiter / 1000,
                            'RPMs: %.1fk rpm') * 1000
                        ui.treeNode("Pins",
                            function()
                                self.settings.redline.soft.pinLengths[1] = ui.slider("##pin1",
                                    self.settings.redline.soft.pinLengths[1],
                                    -self.settings.radius, self.settings.radius,
                                    'Begin pin: %.0fpx')
                                self.settings.redline.soft.pinLengths[2] = ui.slider("##pin2",
                                    self.settings.redline.soft.pinLengths[2],
                                    -self.settings.radius, self.settings.radius,
                                    'End pin: %.0fpx')
                            end)
                        self.settings.redline.soft.width = ui.slider("##width", self.settings.redline.soft.width, 1,
                            16,
                            'Width: %.0fpx')
                        self.settings.redline.soft.offset = ui.slider("##offset", self.settings.redline.soft.offset,
                            -self.settings.radius, self.settings.radius,
                            'Offset: %.0fpx')
                    end)
                    ui.tabItem("Hard", function()
                        if ui.checkbox("Enabled", self.settings.redline.hard.enabled) then
                            self.settings.redline.hard.enabled = not self.settings.redline.hard.enabled
                        end
                        if not self.settings.redline.hard.enabled then return end
                        ui.colorButton("Color", self.settings.redline.hard.color,
                            bit.bor(ui.ColorPickerFlags.PickerHueBar, ui.ColorPickerFlags.AlphaPreviewHalf,
                                ui.ColorPickerFlags.Float, ui.ColorPickerFlags.AlphaBar))
                        ui.sameLine()
                        ui.text("Color (click)")
                        ui.treeNode("Pins",
                            function()
                                self.settings.redline.hard.pinLengths[1] = ui.slider("##pin1",
                                    self.settings.redline.hard.pinLengths[1],
                                    -self.settings.radius, self.settings.radius,
                                    'Begin pin: %.0fpx')
                                self.settings.redline.hard.pinLengths[2] = ui.slider("##pin2",
                                    self.settings.redline.hard.pinLengths[2],
                                    -self.settings.radius, self.settings.radius,
                                    'End pin: %.0fpx')
                            end)
                        self.settings.redline.hard.width = ui.slider("##width", self.settings.redline.hard.width, 1,
                            16,
                            'Width: %.0fpx')
                        self.settings.redline.hard.offset = ui.slider("##offset", self.settings.redline.hard.offset,
                            -self.settings.radius, self.settings.radius,
                            'Offset: %.0fpx')
                    end)
                end)
            end)
            ui.tabItem("Rev numbers", function()
                if ui.checkbox("Enabled", self.settings.revNumbers.enabled) then
                    self.settings.revNumbers.enabled = not self.settings.revNumbers.enabled
                end
                local any_changed;
                local changed
                ui.colorButton("Color", self.settings.revNumbers.color,
                    bit.bor(ui.ColorPickerFlags.PickerHueBar, ui.ColorPickerFlags.AlphaPreviewHalf,
                        ui.ColorPickerFlags.Float, ui.ColorPickerFlags.AlphaBar))
                ui.sameLine()
                ui.text("Color (click)")
                self.settings.revNumbers.size, changed = ui.slider("##size", self.settings.revNumbers.size, 1, 48,
                    'Size: %.0fpx')
                any_changed = any_changed or changed
                self.settings.revNumbers.offset, changed = ui.slider("##offset", self.settings.revNumbers.offset, -48, 48,
                    'Offset: %.0fpx')
                any_changed = any_changed or changed

                if any_changed then
                    UpdateRevNumsCanvas()
                end
            end)
            ui.tabItem("Gauges", function()
                ui.tabBar("AddonGauges", function()
                    ui.tabItem("Boost", function()
                        if ui.checkbox("Enabled", self.settings.boost.enabled) then
                            self.settings.boost.enabled = not self.settings.boost.enabled
                        end

                        ui.colorButton("Color", self.settings.boost.color,
                            bit.bor(ui.ColorPickerFlags.PickerHueBar, ui.ColorPickerFlags.AlphaPreviewHalf,
                                ui.ColorPickerFlags.Float, ui.ColorPickerFlags.AlphaBar))
                        ui.sameLine()
                        ui.text("Color (click)")
                        ui.newLine()

                        if ui.checkbox("negative boost warning", self.settings.boost.negativeBoostWarning) then
                            self.settings.boost.negativeBoostWarning = not self.settings.boost.negativeBoostWarning
                        end
                        if (ui.itemHovered()) then
                            ui.tooltip(function()
                                ui.text("Available on a handful of cars (ex. WDT Enjoy S13)")
                            end)
                        end
                        if self.settings.boost.negativeBoostWarning then
                            ui.colorButton("Negative boost color", self.settings.boost.negativeBoostWarningColor,
                                bit.bor(ui.ColorPickerFlags.PickerHueBar, ui.ColorPickerFlags.AlphaPreviewHalf,
                                    ui.ColorPickerFlags.Float, ui.ColorPickerFlags.AlphaBar))
                            ui.sameLine()
                            ui.text("Negative boost color (click)")
                        end
                        ui.newLine()
                        local any_changed;
                        local changed
                        self.settings.boost.begin, changed = ui.slider("##begin", self.settings.boost.begin, -360, 360,
                            'Begin: %.0fdeg')
                        any_changed = any_changed or changed
                        self.settings.boost.span, changed = ui.slider("##span", self.settings.boost.span, -360, 360,
                            'Span: %.0fdeg')
                        any_changed = any_changed or changed
                        self.settings.boost.width, changed = ui.slider("##width", self.settings.boost.width, 1, 32,
                            'Width: %.0fpx')
                        any_changed = any_changed or changed
                        self.settings.boost.offset, changed = ui.slider("##offset", self.settings.boost.offset, -48, 48,
                            'Offset: %.0fpx')
                        any_changed = any_changed or changed
                        ui.treeNode("Pins",
                            function()
                                self.settings.boost.pinLengths[1], changed = ui.slider("##pin1",
                                    self.settings.boost.pinLengths[1],
                                    -self.settings.radius, self.settings.radius,
                                    'Begin pin: %.0fpx')
                                self.settings.boost.pinLengths[2], changed = ui.slider("##pin2",
                                    self.settings.boost.pinLengths[2],
                                    -self.settings.radius, self.settings.radius,
                                    'End pin: %.0fpx')
                            end)
                        if any_changed then UpdateBoostCanvas() end
                    end)
                    ui.tabItem("Fuel", function()
                        if ui.checkbox("Enabled", self.settings.fuel.enabled) then
                            self.settings.fuel.enabled = not self.settings.fuel.enabled
                        end
                        ui.colorButton("Color", self.settings.fuel.color,
                            bit.bor(ui.ColorPickerFlags.PickerHueBar, ui.ColorPickerFlags.AlphaPreviewHalf,
                                ui.ColorPickerFlags.Float, ui.ColorPickerFlags.AlphaBar))
                        ui.sameLine()
                        ui.text("Color (click)")
                        ui.newLine()

                        self.settings.fuel.lowThreshold = ui.slider("##lowThreshold",
                            self.settings.fuel.lowThreshold * 100, 0,
                            100,
                            'Low fuel threshold: %.0f%%') / 100
                        ui.colorButton("Fuel low color", self.settings.fuel.lowColor,
                            bit.bor(ui.ColorPickerFlags.PickerHueBar, ui.ColorPickerFlags.AlphaPreviewHalf,
                                ui.ColorPickerFlags.Float, ui.ColorPickerFlags.AlphaBar))
                        ui.sameLine()
                        ui.text("Fuel low color (click)")
                        ui.newLine()
                        local any_changed;
                        local changed
                        self.settings.fuel.begin, changed = ui.slider("##begin", self.settings.fuel.begin, -360, 360,
                            'Begin: %.0fdeg')
                        any_changed = any_changed or changed
                        self.settings.fuel.span, changed = ui.slider("##span", self.settings.fuel.span, -360, 360,
                            'Span: %.0fdeg')
                        any_changed = any_changed or changed
                        self.settings.fuel.width, changed = ui.slider("##width", self.settings.fuel.width, 1, 32,
                            'Width: %.0fpx')
                        any_changed = any_changed or changed
                        self.settings.fuel.offset, changed = ui.slider("##offset", self.settings.fuel.offset, -48, 48,
                            'Offset: %.0fpx')
                        any_changed = any_changed or changed
                        ui.treeNode("Pins",
                            function()
                                self.settings.fuel.pinLengths[1] = ui.slider("##pin1",
                                    self.settings.fuel.pinLengths[1],
                                    -self.settings.radius, self.settings.radius,
                                    'Begin pin: %.0fpx')
                                self.settings.fuel.pinLengths[2] = ui.slider("##pin2",
                                    self.settings.fuel.pinLengths[2],
                                    -self.settings.radius, self.settings.radius,
                                    'End pin: %.0fpx')
                            end)
                        if any_changed then UpdateFuelCanvas() end
                    end)
                end)
            end)
        end)
        if ui.button("Reload apps") then
            ac.restartApp()
        end

        if (ui.itemHovered()) then
            ui.tooltip(function()
                ui.text("Useful if rev numbers fail to load (fix someday)")
            end)
        end
    end

    return self
end

return Tacho()
