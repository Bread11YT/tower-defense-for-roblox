-- LocalScript (именно LocalScript!)
-- Куда положить: StarterPlayer -> StarterPlayerScripts
-- Название скрипта: HUD
-- (ЗАМЕНИТЕ старый код целиком)
-- Версия с хабом, выбором сложности и режима

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Theme = require(ReplicatedStorage:WaitForChild("Theme"))
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hubRemotes = ReplicatedStorage:WaitForChild("HubRemotes")
local returnRemote = hubRemotes:WaitForChild("ReturnToHub")
local settingsRemote = hubRemotes:WaitForChild("SetSettings")

local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 1 -- экран загрузки должен быть поверх магазина башен
gui.Parent = playerGui

-- Панель со статистикой (левый верхний угол)
local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(230, 148)
panel.Position = UDim2.fromOffset(16, 16)
panel.BackgroundColor3 = Theme.Panel
panel.BackgroundTransparency = 0.15
panel.BorderSizePixel = 0
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 2) -- острые углы
corner.Parent = panel

Theme.neonStroke(panel, Theme.Cyan)

local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, 14)
padding.PaddingTop = UDim.new(0, 10)
padding.Parent = panel

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.Parent = panel

local function makeLabel(color)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, 30)
	label.BackgroundTransparency = 1
	label.Font = Theme.Font
	label.TextSize = 22
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = panel
	return label
end

local livesLabel = makeLabel(Theme.Magenta)
local moneyLabel = makeLabel(Theme.Yellow)
local waveLabel = makeLabel(Theme.Cyan)
local matchLabel = makeLabel(Color3.new(1, 1, 1)) -- сложность и режим
matchLabel.Size = UDim2.new(1, 0, 0, 22)
matchLabel.TextSize = 16

-- Большая надпись по центру (победа / поражение)
local banner = Instance.new("TextLabel")
banner.Size = UDim2.fromOffset(600, 90)
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Position = UDim2.fromScale(0.5, 0.35)
banner.BackgroundTransparency = 1
banner.Font = Theme.Font
banner.TextSize = 64
banner.TextStrokeColor3 = Theme.Magenta
banner.TextStrokeTransparency = 0.3
banner.Visible = false
banner.Parent = gui

-- Подпись под ней: обратный отсчёт до новой игры
local subBanner = Instance.new("TextLabel")
subBanner.Size = UDim2.fromOffset(600, 40)
subBanner.AnchorPoint = Vector2.new(0.5, 0.5)
subBanner.BackgroundTransparency = 1
subBanner.Font = Theme.Font
subBanner.TextSize = 28
subBanner.TextColor3 = Color3.new(1, 1, 1)
subBanner.TextStrokeColor3 = Theme.Purple
subBanner.TextStrokeTransparency = 0.3
subBanner.Visible = false
subBanner.Parent = gui
subBanner.Position = UDim2.new(0.5, 0, 0.35, 70)

-- Кнопка выхода в хаб (под панелью статистики)
local hubButton = Instance.new("TextButton")
hubButton.Size = UDim2.fromOffset(230, 36)
hubButton.Position = UDim2.fromOffset(16, 174)
hubButton.BackgroundColor3 = Color3.fromRGB(110, 10, 70)
hubButton.Font = Theme.Font
hubButton.TextSize = 18
hubButton.TextColor3 = Color3.new(1, 1, 1)
hubButton.Text = "<< В ХАБ"
hubButton.Parent = gui
Theme.neonStroke(hubButton, Theme.Magenta, 1)

hubButton.Activated:Connect(function()
	returnRemote:FireServer()
end)

-- Плашка в хабе (вверху по центру)
local hubCard = Instance.new("TextLabel")
hubCard.AnchorPoint = Vector2.new(0.5, 0)
hubCard.Position = UDim2.new(0.5, 0, 0, 16)
hubCard.Size = UDim2.fromOffset(340, 44)
hubCard.BackgroundColor3 = Theme.Panel
hubCard.BackgroundTransparency = 0.15
hubCard.BorderSizePixel = 0
hubCard.Font = Theme.Font
hubCard.TextSize = 20
hubCard.TextColor3 = Theme.Cyan
hubCard.Text = "ХАБ  //  войдите в портал"
hubCard.Parent = gui
Theme.neonStroke(hubCard, Theme.Cyan)

----------------------------------------------------------------------
-- Меню матча в хабе: сложность и режим (внизу по центру)
----------------------------------------------------------------------

local menu = Instance.new("Frame")
menu.AnchorPoint = Vector2.new(0.5, 1)
menu.Position = UDim2.new(0.5, 0, 1, -16)
menu.Size = UDim2.fromOffset(560, 178)
menu.BackgroundColor3 = Theme.Panel
menu.BackgroundTransparency = 0.1
menu.BorderSizePixel = 0
menu.Parent = gui
Theme.neonStroke(menu, Theme.Purple)

-- на узких экранах меню уменьшается
local menuScale = Instance.new("UIScale")
menuScale.Parent = menu
local camera = workspace.CurrentCamera
local function fitMenu()
	menuScale.Scale = math.min(1, (camera.ViewportSize.X - 24) / 560)
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitMenu)
fitMenu()

local function makeMenuText(y, height, textSize, color)
	local label = Instance.new("TextLabel")
	label.Position = UDim2.fromOffset(12, y)
	label.Size = UDim2.new(1, -24, 0, height)
	label.BackgroundTransparency = 1
	label.Font = Theme.Font
	label.TextSize = textSize
	label.TextColor3 = color
	label.Parent = menu
	return label
end

local menuTitle = makeMenuText(6, 22, 18, Theme.Cyan)
menuTitle.Text = "НАСТРОЙКИ МАТЧА"

local choices = {} -- все кнопки меню

-- Ряд кнопок: kind - "Difficulty" или "Mode"
local function makeRow(kind, order, options, y)
	local width = (560 - 24 - 8 * (#order - 1)) / #order
	for index, key in ipairs(order) do
		local option = options[key]

		local button = Instance.new("TextButton")
		button.Position = UDim2.fromOffset(12 + (index - 1) * (width + 8), y)
		button.Size = UDim2.fromOffset(width, 40)
		button.BackgroundColor3 = option.Color:Lerp(Color3.new(0, 0, 0), 0.8)
		button.Font = Theme.Font
		button.TextSize = 17
		button.TextColor3 = option.Color
		button.Text = option.Name
		button.Parent = menu

		local stroke = Theme.neonStroke(button, option.Color, 3) -- видна у выбранной кнопки

		button.Activated:Connect(function()
			settingsRemote:FireServer(kind, key)
		end)
		table.insert(choices, { Kind = kind, Key = key, Button = button, Stroke = stroke })
	end
end

makeRow("Difficulty", Config.DifficultyOrder, Config.Difficulties, 34)
makeRow("Mode", Config.ModeOrder, Config.Modes, 82)
local menuInfo = makeMenuText(128, 44, 15, Color3.fromRGB(200, 200, 220))

local function currentSettings()
	return workspace:GetAttribute("Difficulty") or Config.DefaultDifficulty,
		workspace:GetAttribute("Mode") or Config.DefaultMode
end

local function refreshMenu()
	local difficultyName, modeName = currentSettings()
	local locked = workspace:GetAttribute("SettingsLocked") == true

	for _, choice in ipairs(choices) do
		local selected = choice.Key == (choice.Kind == "Difficulty" and difficultyName or modeName)
		choice.Stroke.Enabled = selected
		choice.Button.TextTransparency = (locked and not selected) and 0.6 or 0
	end

	if locked then
		menuInfo.Text = "Идёт бой: настройки заблокированы.\nШагните в портал, чтобы присоединиться"
	else
		local d = Config.Difficulties[difficultyName]
		local goal = modeName == "Endless" and "Волны не кончаются" or ("Пройдите волн: " .. #Config.Waves)
		menuInfo.Text = string.format(
			"Деньги: $%d   Жизни: %d   Здоровье врагов: %d%%\n%s",
			d.StartMoney,
			d.StartLives,
			math.floor(d.Health * 100 + 0.5),
			goal
		)
	end
end

-- Короткая "загрузка" на весь экран при перемещении
local fade = Instance.new("TextLabel")
fade.Size = UDim2.new(1, 0, 1, 200)
fade.Position = UDim2.fromOffset(0, -100) -- закрываем и верхнюю панель Roblox
fade.BackgroundColor3 = Theme.Panel
fade.BorderSizePixel = 0
fade.Font = Theme.Font
fade.TextSize = 36
fade.TextColor3 = Theme.Cyan
fade.TextStrokeColor3 = Theme.Magenta
fade.TextStrokeTransparency = 0.3
fade.ZIndex = 10
fade.Visible = false
fade.Parent = gui

local fadeId = 0
local function showTransition()
	fadeId += 1
	local id = fadeId
	fade.Text = player:GetAttribute("InArena") and "ПОДКЛЮЧЕНИЕ К АРЕНЕ..." or "ВОЗВРАЩЕНИЕ В ХАБ..."
	fade.BackgroundTransparency = 0
	fade.TextTransparency = 0
	fade.TextStrokeTransparency = 0.3
	fade.Visible = true

	task.delay(0.6, function()
		if fadeId ~= id then
			return
		end
		local tween = TweenService:Create(fade, TweenInfo.new(0.5), {
			BackgroundTransparency = 1,
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		})
		tween:Play()
		tween.Completed:Wait()
		if fadeId == id then
			fade.Visible = false
		end
	end)
end

-- Обновление интерфейса из атрибутов игрока и Workspace
local function refresh()
	local inArena = player:GetAttribute("InArena") == true
	panel.Visible = inArena
	hubButton.Visible = inArena
	hubCard.Visible = not inArena
	menu.Visible = not inArena
	refreshMenu()

	local difficultyName, modeName = currentSettings()
	local endless = modeName == "Endless"
	local wave = workspace:GetAttribute("Wave") or 0
	matchLabel.Text = Config.Difficulties[difficultyName].Name .. "  //  " .. Config.Modes[modeName].Name
	matchLabel.TextColor3 = Config.Difficulties[difficultyName].Color

	livesLabel.Text = "Жизни: " .. (workspace:GetAttribute("Lives") or 0)
	moneyLabel.Text = "Деньги: $" .. (workspace:GetAttribute("Money") or 0)
	waveLabel.Text = endless and ("Волна: " .. wave) or string.format("Волна: %d / %d", wave, #Config.Waves)

	local state = inArena and workspace:GetAttribute("GameState")
	if state == "Victory" then
		banner.Text = "ПОБЕДА!"
		banner.TextColor3 = Theme.Cyan
		banner.Visible = true
	elseif state == "Defeat" then
		banner.Text = "ПОРАЖЕНИЕ"
		banner.TextColor3 = Color3.fromRGB(255, 0, 110)
		banner.Visible = true
	else
		banner.Visible = false
	end

	local restartIn = workspace:GetAttribute("RestartIn")
	if state and restartIn then
		subBanner.Text = "Возвращение в хаб через " .. restartIn
		if endless then
			subBanner.Text = "Вы дошли до волны " .. wave .. ". В хаб через " .. restartIn
		end
		subBanner.Visible = true
	else
		subBanner.Visible = false
	end
end

for _, name in ipairs({ "Lives", "Money", "Wave", "GameState", "RestartIn", "Difficulty", "Mode", "SettingsLocked" }) do
	workspace:GetAttributeChangedSignal(name):Connect(refresh)
end

local wasInArena = player:GetAttribute("InArena") == true
player:GetAttributeChangedSignal("InArena"):Connect(function()
	refresh()
	local inArena = player:GetAttribute("InArena") == true
	if inArena ~= wasInArena then
		wasInArena = inArena
		showTransition()
	end
end)

refresh()
