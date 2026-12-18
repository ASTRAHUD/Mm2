-- ============================================
-- ASTRA HUD v2.0 - Murder Mystery 2
-- ============================================
-- Presiona G para abrir/cerrar.

do
    local CoreGui = game:GetService("CoreGui")
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local Camera = workspace.CurrentCamera
    local localPlayer = Players.LocalPlayer
    local Mouse = localPlayer:GetMouse()

    local bgImage = "https://cdn.discordapp.com/attachments/1556410637523886082/1565474141572694147/IMG_2521.jpg?ex=6ae65a68&is=6ae508e8&hm=f12bb2c222e62c095e4a1328986346632a6d750f923752638bd694f8e59003df&"

    -- ============================================
    -- CARGA DE WINDUI
    -- ============================================
    local WindUI
    pcall(function()
        WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()
    end)
    if not WindUI then
        pcall(function()
            WindUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/source.lua"))()
        end)
    end
    if not WindUI then return end

    -- ============================================
    -- CONFIGURACIÓN GLOBAL
    -- ============================================
    local Config = {
        ESP = {
            Enabled = true,
            RoleESP = true,
            Box = true,
            Tracer = true,
            Name = true,
            Distance = true,
            Health = true,
            CoinESP = true,
            GunESP = true,
            MaxDist = 2500,
            MurdererColor = Color3.fromRGB(255, 55, 55),
            SheriffColor = Color3.fromRGB(60, 140, 255),
            InnocentColor = Color3.fromRGB(80, 220, 120),
        },
        Combat = {
            Aimbot = false,
            SilentAim = false,
            AutoStab = false,
            AutoShoot = false,
            AimKey = Enum.UserInputType.MouseButton2,
            FOV = 130,
            Smoothness = 0.14,
            TargetRole = "Murderer", -- Murderer / Sheriff / Any
        },
        Misc = {
            FullBright = false,
            Fly = false,
            Noclip = false,
            Speed = 16,
        }
    }

    -- ============================================
    -- ESTADO INTERNO
    -- ============================================
    local roleCache = {}
    local espCache = {}
    local espFolder = nil
    local holdingAim = false
    local currentTarget = nil
    local fovCircle = nil
    local originalFog = nil
    local flyConnection = nil
    local noclipConnection = nil

    -- ============================================
    -- CREAR VENTANA
    -- ============================================
    local Window = WindUI:CreateWindow({
        Title = "ASTRA HUD",
        Icon = bgImage,
        Author = "ASTRA v2.0",
        Folder = "ASTRA_Config",
        Size = UDim2.fromOffset(700, 450),
        Theme = "Dark",
        BackgroundImage = bgImage,
        BackgroundTransparency = 0.35,
        Transparent = false,
        Resizable = true,
        KeyCode = Enum.KeyCode.G
    })

    UserInputService.InputBegan:Connect(function(input, processed)
        if processed then return end
        if input.KeyCode == Enum.KeyCode.G and Window then
            if Window.Toggle then Window:Toggle() elseif Window.SetVisible then Window:SetVisible(not Window.Visible) end
        end
    end)

    -- ============================================
    -- UTILIDADES DE ROLES (MEJORADO)
    -- ============================================
    local function hasKnife(container)
        if not container then return false end
        for _, v in ipairs(container:GetChildren()) do
            if v:IsA("Tool") and v.Name:lower():find("knife") then return true end
        end
        return false
    end

    local function hasGun(container)
        if not container then return false end
        for _, v in ipairs(container:GetChildren()) do
            if v:IsA("Tool") and (v.Name:lower():find("gun") or v.Name:lower():find("sheriff")) then return true end
        end
        return false
    end

    local function getRoleFromTools(player)
        local char = player.Character
        local backpack = player:FindFirstChildOfClass("Backpack")
        if (char and hasKnife(char)) or hasKnife(backpack) then return "Murderer" end
        if (char and hasGun(char)) or hasGun(backpack) then return "Sheriff" end
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then return "Dead" end
        return nil
    end

    local function getRole(player)
        if player == localPlayer then
            local r = getRoleFromTools(player)
            return r or "Innocent"
        end
        if roleCache[player] then return roleCache[player] end
        local r = getRoleFromTools(player)
        if r then roleCache[player] = r; return r end
        return "Innocent"
    end

    local function colorForRole(role)
        if role == "Murderer" then return Config.ESP.MurdererColor
        elseif role == "Sheriff" then return Config.ESP.SheriffColor
        elseif role == "Dead" then return Color3.fromRGB(80, 80, 80)
        else return Config.ESP.InnocentColor end
    end

    -- ============================================
    -- ESP (MEJORADO)
    -- ============================================
    local function ensureEspFolder()
        if not espFolder or not espFolder.Parent then
            espFolder = Instance.new("Folder")
            espFolder.Name = "ASTRA_ESP"
            pcall(function() espFolder.Parent = CoreGui end)
            if not espFolder.Parent then espFolder.Parent = localPlayer.PlayerGui end
        end
        return espFolder
    end

    local function destroyESP(player)
        if espCache[player] then
            for _, obj in ipairs(espCache[player]) do
                pcall(function() obj:Destroy() end)
            end
            espCache[player] = nil
        end
    end

    local function createESP(player)
        if player == localPlayer then return end
        if espCache[player] then return end
        local char = player.Character
        if not char then return end
        local root = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not root or not hum then return end

        local role = getRole(player)
        local color = colorForRole(role)
        local folder = ensureEspFolder()
        local objetos = {}

        -- Highlight
        local highlight = Instance.new("Highlight")
        highlight.Name = "ASTRA_HL_" .. player.Name
        highlight.FillColor = color
        highlight.OutlineColor = color
        highlight.FillTransparency = 0.6
        highlight.OutlineTransparency = 0.1
        highlight.Adornee = char
        highlight.Parent = folder
        table.insert(objetos, highlight)

        -- Billboard
        local billboard = Instance.new("BillboardGui")
        billboard.Name = "ASTRA_BB_" .. player.Name
        billboard.Size = UDim2.new(0, 180, 0, 70)
        billboard.StudsOffset = Vector3.new(0, 3.5, 0)
        billboard.AlwaysOnTop = true
        billboard.Adornee = root
        billboard.Parent = folder
        table.insert(objetos, billboard)

        local fondo = Instance.new("Frame")
        fondo.Size = UDim2.new(1, 0, 1, 0)
        fondo.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
        fondo.BackgroundTransparency = 0.7
        fondo.Parent = billboard
        table.insert(objetos, fondo)

        local nombre = Instance.new("TextLabel")
        nombre.Size = UDim2.new(1, -4, 0, 20)
        nombre.Position = UDim2.new(0, 2, 0, 2)
        nombre.BackgroundTransparency = 1
        nombre.Text = player.Name
        nombre.TextColor3 = color
        nombre.Font = Enum.Font.GothamBold
        nombre.TextSize = 13
        nombre.Parent = fondo
        table.insert(objetos, nombre)

        local rolLabel = Instance.new("TextLabel")
        rolLabel.Size = UDim2.new(1, -4, 0, 16)
        rolLabel.Position = UDim2.new(0, 2, 0, 24)
        rolLabel.BackgroundTransparency = 1
        rolLabel.Text = role
        rolLabel.TextColor3 = color
        rolLabel.Font = Enum.Font.GothamBold
        rolLabel.TextSize = 12
        rolLabel.Parent = fondo
        table.insert(objetos, rolLabel)

        local distLabel = Instance.new("TextLabel")
        distLabel.Size = UDim2.new(1, -4, 0, 14)
        distLabel.Position = UDim2.new(0, 2, 0, 42)
        distLabel.BackgroundTransparency = 1
        distLabel.Text = ""
        distLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
        distLabel.Font = Enum.Font.Gotham
        distLabel.TextSize = 11
        distLabel.Parent = fondo
        table.insert(objetos, distLabel)

        espCache[player] = objetos
    end

    local function updateESP()
        if not Config.ESP.Enabled then return end
        local myChar = localPlayer.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        if not myRoot then return end

        for _, player in ipairs(Players:GetPlayers()) do
            if player == localPlayer then continue end
            local char = player.Character
            if char then
                if not espCache[player] then createESP(player) end
                local objetos = espCache[player]
                if objetos and objetos[1] then
                    local role = getRole(player)
                    local color = colorForRole(role)
                    pcall(function()
                        objetos[1].FillColor = color
                        objetos[1].OutlineColor = color
                    end)
                    if objetos[2] and objetos[2].Adornee then
                        local root = char:FindFirstChild("HumanoidRootPart")
                        if root then
                            local dist = (root.Position - myRoot.Position).Magnitude
                            if dist > Config.ESP.MaxDist then
                                objetos[2].Enabled = false
                            else
                                objetos[2].Enabled = true
                                if objetos[4] then objetos[4].Text = role end
                                if objetos[5] then objetos[5].Text = math.floor(dist) .. " studs" end
                            end
                        end
                    end
                end
            else
                destroyESP(player)
            end
        end
    end

    -- ============================================
    -- COMBATE: AIMBOT / SILENT AIM
    -- ============================================
    local function getTarget()
        local myChar = localPlayer.Character
        if not myChar then return nil end
        local best, bestDist = nil, math.huge
        local mousePos = UserInputService:GetMouseLocation()
        for _, player in ipairs(Players:GetPlayers()) do
            if player == localPlayer then continue end
            local char = player.Character
            if not char then continue end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then continue end
            local head = char:FindFirstChild("Head")
            if not head then continue end
            local role = getRole(player)
            if Config.Combat.TargetRole ~= "Any" and role ~= Config.Combat.TargetRole then continue end
            local pos, onScreen = Camera:WorldToViewportPoint(head.Position)
            if not onScreen then continue end
            local dist = (Vector2.new(pos.X, pos.Y) - mousePos).Magnitude
            if dist < Config.Combat.FOV and dist < bestDist then
                bestDist = dist
                best = player
            end
        end
        return best
    end

    local function updateAimbot()
        if not Config.Combat.Aimbot then return end
        if not holdingAim then return end
        local target = getTarget()
        if target and target.Character then
            local head = target.Character:FindFirstChild("Head")
            if head then
                local look = CFrame.new(Camera.CFrame.Position, head.Position)
                Camera.CFrame = Camera.CFrame:Lerp(look, Config.Combat.Smoothness)
            end
        end
    end

    -- ============================================
    -- MISC: FULLBRIGHT / FLY / NOCLIP
    -- ============================================
    local function setFullBright(enabled)
        if enabled then
            originalFog = Lighting.FogEnd
            Lighting.FogEnd = 100000
            Lighting.Ambient = Color3.fromRGB(255, 255, 255)
        else
            Lighting.FogEnd = originalFog or 1000
            Lighting.Ambient = Color3.fromRGB(70, 70, 70)
        end
    end

    local function setNoclip(enabled)
        if noclipConnection then noclipConnection:Disconnect(); noclipConnection = nil end
        if enabled then
            noclipConnection = RunService.Stepped:Connect(function()
                local char = localPlayer.Character
                if char then
                    for _, part in ipairs(char:GetDescendants()) do
                        if part:IsA("BasePart") then part.CanCollide = false end
                    end
                end
            end)
        end
    end

    -- ============================================
    -- PESTAÑA INICIO
    -- ============================================
    local TabInicio = Window:Tab({ Title = "Inicio", Icon = "home" })
    TabInicio:Section({ Title = "ASTRA HUD v2.0" })
    TabInicio:Paragraph({
        Title = "Bienvenido",
        Desc = "HUD avanzado para Murder Mystery 2. Presiona G para abrir/cerrar."
    })

    -- ============================================
    -- PESTAÑA ESP
    -- ============================================
    local TabESP = Window:Tab({ Title = "ESP", Icon = "eye" })
    local SecESP = TabESP:Section({ Title = "Jugadores" })

    SecESP:Toggle({
        Title = "Activar ESP",
        Desc = "Muestra información de todos los jugadores",
        Value = Config.ESP.Enabled,
        Callback = function(v) Config.ESP.Enabled = v; if not v then for p in pairs(espCache) do destroyESP(p) end end end
    })

    SecESP:Toggle({
        Title = "Mostrar Rol",
        Desc = "Murderer / Sheriff / Innocent",
        Value = Config.ESP.RoleESP,
        Callback = function(v) Config.ESP.RoleESP = v end
    })

    SecESP:Toggle({
        Title = "Mostrar Distancia",
        Value = Config.ESP.Distance,
        Callback = function(v) Config.ESP.Distance = v end
    })

    SecESP:Slider({
        Title = "Distancia Máxima",
        Min = 500, Max = 5000, Value = Config.ESP.MaxDist,
        Callback = function(v) Config.ESP.MaxDist = v end
    })

    local SecWorld = TabESP:Section({ Title = "Mundo" })
    SecWorld:Toggle({
        Title = "ESP de Monedas",
        Value = Config.ESP.CoinESP,
        Callback = function(v) Config.ESP.CoinESP = v end
    })
    SecWorld:Toggle({
        Title = "ESP de Armas Caídas",
        Value = Config.ESP.GunESP,
        Callback = function(v) Config.ESP.GunESP = v end
    })

    -- ============================================
    -- PESTAÑA COMBATE
    -- ============================================
    local TabCombat = Window:Tab({ Title = "Combate", Icon = "sword" })
    local SecAim = TabCombat:Section({ Title = "Aimbot" })

    SecAim:Toggle({
        Title = "Activar Aimbot",
        Desc = "Mantén clic derecho para apuntar",
        Value = Config.Combat.Aimbot,
        Callback = function(v) Config.Combat.Aimbot = v end
    })

    SecAim:Toggle({
        Title = "Silent Aim",
        Desc = "Redirige los disparos al objetivo",
        Value = Config.Combat.SilentAim,
        Callback = function(v) Config.Combat.SilentAim = v end
    })

    SecAim:Slider({
        Title = "FOV",
        Min = 40, Max = 400, Value = Config.Combat.FOV,
        Callback = function(v) Config.Combat.FOV = v end
    })

    SecAim:Slider({
        Title = "Suavidad",
        Min = 0.05, Max = 0.5, Value = Config.Combat.Smoothness,
        Callback = function(v) Config.Combat.Smoothness = v end
    })

    SecAim:Dropdown({
        Title = "Objetivo",
        Values = { "Murderer", "Sheriff", "Any" },
        Value = Config.Combat.TargetRole,
        Callback = function(v) Config.Combat.TargetRole = v end
    })

    local SecAuto = TabCombat:Section({ Title = "Automático" })
    SecAuto:Toggle({
        Title = "Auto Stab",
        Desc = "Ataca automáticamente con el cuchillo",
        Value = Config.Combat.AutoStab,
        Callback = function(v) Config.Combat.AutoStab = v end
    })
    SecAuto:Toggle({
        Title = "Auto Shoot",
        Desc = "Dispara automáticamente al Murderer",
        Value = Config.Combat.AutoShoot,
        Callback = function(v) Config.Combat.AutoShoot = v end
    })

    -- ============================================
    -- PESTAÑA MISC
    -- ============================================
    local TabMisc = Window:Tab({ Title = "Misc", Icon = "settings" })
    local SecMisc = TabMisc:Section({ Title = "Utilidades" })

    SecMisc:Toggle({
        Title = "FullBright",
        Value = Config.Misc.FullBright,
        Callback = function(v) Config.Misc.FullBright = v; setFullBright(v) end
    })
    SecMisc:Toggle({
        Title = "Noclip",
        Value = Config.Misc.Noclip,
        Callback = function(v) Config.Misc.Noclip = v; setNoclip(v) end
    })
    SecMisc:Slider({
        Title = "Velocidad",
        Min = 16, Max = 200, Value = Config.Misc.Speed,
        Callback = function(v)
            Config.Misc.Speed = v
            local char = localPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum then hum.WalkSpeed = v end
        end
    })

    -- ============================================
    -- LOOPS
    -- ============================================
    RunService.Heartbeat:Connect(function()
        updateESP()
        updateAimbot()
    end)

    -- Input para aimbot
    UserInputService.InputBegan:Connect(function(input, processed)
        if processed then return end
        if input.UserInputType == Config.Combat.AimKey then holdingAim = true end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Config.Combat.AimKey then holdingAim = false end
    end)

    -- Limpieza al salir
    Players.PlayerRemoving:Connect(function(player)
        destroyESP(player)
        roleCache[player] = nil
    end)

    -- Notificación
    WindUI:Notify({
        Title = "ASTRA HUD v2.0",
        Content = "Cargado. Presiona G para abrir.",
        Duration = 3
    })
end￼Enter
