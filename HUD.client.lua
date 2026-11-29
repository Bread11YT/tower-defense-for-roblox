-- LocalScript (именно LocalScript!)
-- Куда положить: StarterPlayer -> StarterPlayerScripts
-- Название скрипта: HUD
-- (ЗАМЕНИТЕ старый код целиком)
-- Версия с хабом: панель только на арене, кнопка "В хаб", экран перехода

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Theme = require(ReplicatedStorage:WaitForChild("Theme"))
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local returnRemote = ReplicatedStorage:WaitForChild("HubRemotes"):WaitForChild("ReturnToHub")

local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 1 -- экран загрузки должен быть поверх магазина башен
gui.Parent = playerGui

-- Панель со статистикой (левый верхний угол)
local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(230, 120)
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
hubButton.Position = UDim2.fromOffset(16, 146)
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

	livesLabel.Text = "Жизни: " .. (workspace:GetAttribute("Lives") or 0)
	moneyLabel.Text = "Деньги: $" .. (workspace:GetAttribute("Money") or 0)
	waveLabel.Text = string.format("Волна: %d / %d", workspace:GetAttribute("Wave") or 0, #Config.Waves)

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
		subBanner.Visible = true
	else
		subBanner.Visible = false
	end
end

for _, name in ipairs({ "Lives", "Money", "Wave", "GameState", "RestartIn" }) do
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
