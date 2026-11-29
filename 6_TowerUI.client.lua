-- LocalScript (именно LocalScript!)
-- Куда положить: StarterPlayer -> StarterPlayerScripts
-- Название скрипта: TowerUI (НОВЫЙ скрипт)
-- Магазин башен, панель улучшения/продажи и обработка кликов по площадкам.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local remotes = ReplicatedStorage:WaitForChild("TowerRemotes")
local placeRemote = remotes:WaitForChild("Place")
local upgradeRemote = remotes:WaitForChild("Upgrade")
local sellRemote = remotes:WaitForChild("Sell")
local notifyRemote = remotes:WaitForChild("Notify")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera
local padsFolder = workspace:WaitForChild("TowerPads")
local towersFolder = workspace:WaitForChild("Towers")

local selectedType = Config.TowerOrder[1] -- тип башни, выбранный в магазине
local selectedPad = nil -- площадка с башней, выбранной для улучшения

local WHITE = Color3.new(1, 1, 1)

local gui = Instance.new("ScreenGui")
gui.Name = "TowerUI"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local function addCorner(object, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = object
end

local function addPadding(object, size)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, size)
	padding.PaddingRight = UDim.new(0, size)
	padding.PaddingTop = UDim.new(0, size)
	padding.PaddingBottom = UDim.new(0, size)
	padding.Parent = object
end

----------------------------------------------------------------------
-- Магазин башен (внизу по центру)
----------------------------------------------------------------------

local shop = Instance.new("Frame")
shop.AnchorPoint = Vector2.new(0.5, 1)
shop.Position = UDim2.new(0.5, 0, 1, -16)
shop.Size = UDim2.fromOffset(0, 0)
shop.AutomaticSize = Enum.AutomaticSize.XY
shop.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
shop.BackgroundTransparency = 0.2
shop.BorderSizePixel = 0
shop.Parent = gui
addCorner(shop, 10)
addPadding(shop, 8)

local shopLayout = Instance.new("UIListLayout")
shopLayout.FillDirection = Enum.FillDirection.Horizontal
shopLayout.Padding = UDim.new(0, 8)
shopLayout.SortOrder = Enum.SortOrder.LayoutOrder
shopLayout.Parent = shop

local shopButtons = {}

for index, typeName in ipairs(Config.TowerOrder) do
	local base = Config.Towers[typeName]

	local button = Instance.new("TextButton")
	button.Size = UDim2.fromOffset(130, 76)
	button.LayoutOrder = index
	button.BackgroundColor3 = base.Color:Lerp(Color3.new(0, 0, 0), 0.55)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 17
	button.TextColor3 = WHITE
	button.Text = string.format("[%d] %s\n$%d", index, base.Name, base.Cost)
	button.Parent = shop
	addCorner(button, 8)

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border -- обводка кнопки, а не текста
	stroke.Thickness = 3
	stroke.Color = WHITE
	stroke.Parent = button

	shopButtons[typeName] = { Button = button, Stroke = stroke }
end

local function refreshShop()
	local money = workspace:GetAttribute("Money") or 0
	for typeName, entry in pairs(shopButtons) do
		entry.Stroke.Enabled = (typeName == selectedType)
		entry.Button.TextTransparency = (money >= Config.Towers[typeName].Cost) and 0 or 0.5
	end
end

local function selectType(typeName)
	if typeName and Config.Towers[typeName] then
		selectedType = typeName
		refreshShop()
	end
end

for typeName, entry in pairs(shopButtons) do
	entry.Button.Activated:Connect(function()
		selectType(typeName)
	end)
end

----------------------------------------------------------------------
-- Панель выбранной башни: улучшение и продажа (справа внизу)
----------------------------------------------------------------------

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(1, 1)
panel.Position = UDim2.new(1, -16, 1, -16)
panel.Size = UDim2.fromOffset(270, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
panel.BackgroundTransparency = 0.2
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = gui
addCorner(panel, 10)
addPadding(panel, 10)

local panelLayout = Instance.new("UIListLayout")
panelLayout.Padding = UDim.new(0, 6)
panelLayout.SortOrder = Enum.SortOrder.LayoutOrder
panelLayout.Parent = panel

local function makePanelLabel(order, height, textSize, color)
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, height)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = textSize
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.Parent = panel
	return label
end

local function makePanelButton(order, color)
	local button = Instance.new("TextButton")
	button.LayoutOrder = order
	button.Size = UDim2.new(1, 0, 0, 38)
	button.BackgroundColor3 = color
	button.Font = Enum.Font.GothamBold
	button.TextSize = 18
	button.TextColor3 = WHITE
	button.Parent = panel
	addCorner(button, 8)
	return button
end

local titleLabel = makePanelLabel(1, 26, 20, WHITE)
local statsLabel = makePanelLabel(2, 40, 15, Color3.fromRGB(200, 200, 200))
local upgradeButton = makePanelButton(3, Color3.fromRGB(50, 140, 70))
local sellButton = makePanelButton(4, Color3.fromRGB(150, 60, 60))

----------------------------------------------------------------------
-- Кольцо радиуса вокруг выбранной башни (видно только вам)
----------------------------------------------------------------------

local ring = Instance.new("Part")
ring.Name = "RangeRing"
ring.Shape = Enum.PartType.Cylinder
ring.Anchored = true
ring.CanCollide = false
ring.CanQuery = false
ring.CanTouch = false
ring.CastShadow = false
ring.Material = Enum.Material.Neon
ring.Color = WHITE
ring.Transparency = 0.85

local function showRing(pad, range)
	ring.Size = Vector3.new(0.2, range * 2, range * 2)
	-- цилиндр лежит вдоль оси X, поворачиваем, чтобы он стал "блином"
	ring.CFrame = CFrame.new(pad.Position + Vector3.new(0, pad.Size.Y / 2 + 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace
end

local function refreshPanel()
	if not selectedPad or not selectedPad:GetAttribute("TowerType") then
		selectedPad = nil
		panel.Visible = false
		ring.Parent = nil
		return
	end

	local typeName = selectedPad:GetAttribute("TowerType")
	local level = selectedPad:GetAttribute("TowerLevel") or 1
	local invested = selectedPad:GetAttribute("Invested") or 0
	local money = workspace:GetAttribute("Money") or 0

	local base = Config.Towers[typeName]
	local stats = Config.getTowerStats(typeName, level)

	titleLabel.Text = string.format("%s - ур. %d/%d", base.Name, level, Config.MaxTowerLevel)
	statsLabel.Text = string.format(
		"Урон: %d   Радиус: %d\nВыстрелов в секунду: %.1f",
		stats.Damage,
		stats.Range,
		1 / stats.Cooldown
	)

	if level >= Config.MaxTowerLevel then
		upgradeButton.Text = "Максимальный уровень"
		upgradeButton.TextTransparency = 0.5
	else
		local cost = Config.getUpgradeCost(typeName, level)
		upgradeButton.Text = string.format("Улучшить ($%d)", cost)
		upgradeButton.TextTransparency = (money >= cost) and 0 or 0.5
	end

	sellButton.Text = string.format("Продать (+$%d)", math.floor(invested * Config.SellRefund))

	showRing(selectedPad, stats.Range)
	panel.Visible = true
end

local function selectPad(pad)
	selectedPad = pad
	refreshPanel()
end

upgradeButton.Activated:Connect(function()
	if selectedPad then
		upgradeRemote:FireServer(selectedPad)
	end
end)

sellButton.Activated:Connect(function()
	if selectedPad then
		sellRemote:FireServer(selectedPad)
	end
end)

-- Следим за изменениями данных башен на площадках
for _, pad in ipairs(padsFolder:GetChildren()) do
	for _, attribute in ipairs({ "TowerType", "TowerLevel", "Invested" }) do
		pad:GetAttributeChangedSignal(attribute):Connect(function()
			if pad == selectedPad then
				refreshPanel()
			end
		end)
	end
end

workspace:GetAttributeChangedSignal("Money"):Connect(function()
	refreshShop()
	refreshPanel()
end)

----------------------------------------------------------------------
-- Всплывающие сообщения ("Не хватает денег")
----------------------------------------------------------------------

local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 1)
toast.Position = UDim2.new(0.5, 0, 1, -130)
toast.Size = UDim2.fromOffset(360, 36)
toast.BackgroundColor3 = Color3.fromRGB(150, 50, 50)
toast.BackgroundTransparency = 0.1
toast.Font = Enum.Font.GothamBold
toast.TextSize = 18
toast.TextColor3 = WHITE
toast.Visible = false
toast.Parent = gui
addCorner(toast, 8)

local toastId = 0
local function showToast(text)
	toastId += 1
	local id = toastId
	toast.Text = text
	toast.Visible = true
	task.delay(2.5, function()
		if toastId == id then
			toast.Visible = false
		end
	end)
end

notifyRemote.OnClientEvent:Connect(showToast)

----------------------------------------------------------------------
-- Клики по площадкам и башням, горячие клавиши
----------------------------------------------------------------------

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { padsFolder, towersFolder }

local function getPadUnderMouse()
	local position = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(position.X, position.Y)
	local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, rayParams)
	if not result then
		return nil
	end

	local instance = result.Instance
	if instance.Parent == padsFolder then
		return instance
	end

	-- попали в саму башню: достаём ссылку на её площадку
	local ref = instance:FindFirstChild("Pad")
	if ref and ref:IsA("ObjectValue") then
		return ref.Value
	end
	return nil
end

local HOTKEYS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
}

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return -- клик по кнопке интерфейса или ввод в чат
	end

	local inputType = input.UserInputType
	if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
		local pad = getPadUnderMouse()
		if not pad then
			selectPad(nil)
		elseif pad:GetAttribute("TowerType") then
			selectPad(pad) -- на площадке уже есть башня: открываем улучшение
		else
			selectPad(nil)
			placeRemote:FireServer(pad, selectedType)
		end
	elseif inputType == Enum.UserInputType.Keyboard then
		local index = HOTKEYS[input.KeyCode]
		if index then
			selectType(Config.TowerOrder[index])
		elseif input.KeyCode == Enum.KeyCode.Escape then
			selectPad(nil)
		end
	end
end)

refreshShop()
