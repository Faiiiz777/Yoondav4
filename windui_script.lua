-- ═══════════════════════════════════════════
-- YoondaCha Hub - WindUI
-- ═══════════════════════════════════════════

local WindUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua"))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- ═══════════════════════════════════════════
-- FLOATING BUTTON SYSTEM (pink pill style)
-- ═══════════════════════════════════════════
local FloatingGui = Instance.new("ScreenGui")
FloatingGui.Name = "YoondaChaFloating"
FloatingGui.IgnoreGuiInset = true
FloatingGui.ResetOnSpawn = false
FloatingGui.DisplayOrder = 50
FloatingGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
FloatingGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local floatingButtons = {}
local floatLocked = false   -- when true, dragging is disabled
local floatBtnW  = 160      -- current button width
local floatBtnH  = 50       -- current button height

-- Apply size to every existing button
local function applyButtonSize(w, h)
	for _, btn in pairs(floatingButtons) do
		btn.Size = UDim2.fromOffset(w, h)
	end
end

local function createFloatingButton(id, text, callback)
	if floatingButtons[id] then return end

	local btn = Instance.new("TextButton")
	btn.Name = id
	btn.Text = text
	btn.Font = Enum.Font.GothamBold
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextScaled = true
	btn.TextWrapped = true
	btn.AutoButtonColor = false
	btn.AnchorPoint = Vector2.new(0.5, 0.5)
	btn.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
	btn.BorderSizePixel = 0
	btn.ClipsDescendants = true
	btn.Position = UDim2.fromOffset(120 + (#floatingButtons * 20), 90)
	btn.Size = UDim2.fromOffset(floatBtnW, floatBtnH)
	btn.ZIndex = 5
	btn.Parent = FloatingGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(255, 105, 180)
	stroke.Thickness = 2.5
	stroke.Parent = btn

	local glowFrame = Instance.new("Frame")
	glowFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	glowFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
	glowFrame.Size = UDim2.new(1, 12, 1, 12)
	glowFrame.BackgroundColor3 = Color3.fromRGB(255, 105, 180)
	glowFrame.BackgroundTransparency = 0.75
	glowFrame.BorderSizePixel = 0
	glowFrame.ZIndex = 4
	glowFrame.Parent = btn
	local glowCorner = Instance.new("UICorner")
	glowCorner.CornerRadius = UDim.new(1, 0)
	glowCorner.Parent = glowFrame

	-- Draggable (respects floatLocked)
	local dragging, dragStart, startPos = false, nil, nil
	btn.InputBegan:Connect(function(input)
		if floatLocked then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = btn.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if floatLocked then dragging = false return end
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			btn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	btn.MouseButton1Click:Connect(callback)
	floatingButtons[id] = btn
end

local function removeFloatingButton(id)
	if floatingButtons[id] then
		floatingButtons[id]:Destroy()
		floatingButtons[id] = nil
	end
end

-- ═══════════════════════════════════════════
-- WIND UI WINDOW
-- ═══════════════════════════════════════════
local Window = WindUI:CreateWindow({
	Title = "YoondaCha Hub",
	Icon = "star",
	Folder = "YoondaCha",
	Theme = "Rose",
	NewElements = true,
	HideSearchBar = false,
	OpenButton = {
		Title = "Open Hub",
	},
})

local function Notify(title, content)
	WindUI:Notify({
		Title = title,
		Content = content,
		Duration = 3,
	})
end

-- ═══════════════════════════════════════════
-- MM2 HELPERS
-- ═══════════════════════════════════════════
local playerData = {}

local function isMurderer(player)
	if player.Backpack:FindFirstChild("Knife") then return true end
	if player.Character and player.Character:FindFirstChild("Knife") then return true end
	return false
end
local function isSheriff(player)
	if player.Backpack:FindFirstChild("Gun") then return true end
	if player.Character and player.Character:FindFirstChild("Gun") then return true end
	return false
end
local function getLocalRole()
	if isMurderer(LocalPlayer) then return "Murderer" end
	if isSheriff(LocalPlayer) then return "Sheriff" end
	return "Innocent"
end

local function findMurderer()
	for _, p in ipairs(Players:GetPlayers()) do
		if isMurderer(p) then return p end
	end
	return nil
end
local function findSheriff()
	for _, p in ipairs(Players:GetPlayers()) do
		if isSheriff(p) then return p end
	end
	return nil
end
local function getMap()
	for _, o in ipairs(workspace:GetChildren()) do
		if o:FindFirstChild("CoinContainer") and o:FindFirstChild("Spawns") then return o end
	end
	return nil
end

-- ═══════════════════════════════════════════
-- LOCK-ON HELPERS
-- ═══════════════════════════════════════════
local lockState = {
	enabled = false,
	FOV = 70,
	target = nil,
}

local function isVisible(head)
	local character = head.Parent
	if not character then return false end
	local origin = Camera.CFrame.Position
	local direction = head.Position - origin
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {LocalPlayer.Character, character}
	local result = workspace:Raycast(origin, direction, params)
	return result == nil
end

local function isTargetValid(head)
	if not head or not head.Parent then return false end
	local hum = head.Parent:FindFirstChild("Humanoid")
	if not hum or hum.Health <= 0 then return false end
	if not isVisible(head) then return false end
	return true
end

local function isValidLockTarget(player)
	local myRole = getLocalRole()
	if myRole == "Murderer" then return player ~= LocalPlayer
	elseif myRole == "Sheriff" or myRole == "Innocent" then return isMurderer(player) end
	return false
end

local function getNearestTarget()
	local closest, closestDist = nil, math.huge
	local screenCenter = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer and isValidLockTarget(player) then
			local character = player.Character
			if character then
				local head = character:FindFirstChild("Head")
				local hum = character:FindFirstChild("Humanoid")
				if head and hum and hum.Health > 0 and isVisible(head) then
					local screenPos, onScreen = Camera:WorldToViewportPoint(head.Position)
					if onScreen then
						local dist = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
						if dist < lockState.FOV and dist < closestDist then
							closestDist = dist
							closest = head
						end
					end
				end
			end
		end
	end
	return closest
end

local function getNearestByDistance()
	local closest, closestDist = nil, math.huge
	local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			local character = player.Character
			if character then
				local head = character:FindFirstChild("Head")
				local hum = character:FindFirstChild("Humanoid")
				if head and hum and hum.Health > 0 and isVisible(head) then
					local dist = (hrp.Position - head.Position).Magnitude
					if dist < closestDist then closestDist = dist closest = head end
				end
			end
		end
	end
	return closest
end

RunService.Heartbeat:Connect(function()
	if lockState.enabled then
		local myRole = getLocalRole()
		if myRole == "Murderer" then
			if not isTargetValid(lockState.target) then lockState.target = getNearestByDistance() end
			if lockState.target then
				local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
				if hrp then
					local targetPos = Vector3.new(lockState.target.Position.X, hrp.Position.Y, lockState.target.Position.Z)
					hrp.CFrame = CFrame.new(hrp.Position, targetPos)
				end
			end
		else
			if not isTargetValid(lockState.target) then lockState.target = getNearestTarget() end
			if lockState.target then
				Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, lockState.target.Position)
			end
		end
	end
end)

local function onCharacterAdded()
	task.delay(0.5, function()
		if lockState.enabled and not isTargetValid(lockState.target) then
			if getLocalRole() == "Murderer" then lockState.target = getNearestByDistance()
			else lockState.target = getNearestTarget() end
		end
	end)
end
for _, p in ipairs(Players:GetPlayers()) do
	if p ~= LocalPlayer then
		if p.Character then onCharacterAdded() end
		p.CharacterAdded:Connect(onCharacterAdded)
	end
end
Players.PlayerAdded:Connect(function(p)
	if p ~= LocalPlayer then
		p.CharacterAdded:Connect(onCharacterAdded)
	end
end)

-- ═══════════════════════════════════════════
-- MM2 TAB
-- ═══════════════════════════════════════════
local MM2Tab = Window:Tab({ Title = "Murder Mystery 2", Icon = "sword" })

-- ═══════════════════════════════════════════
-- ESP SECTION
-- ═══════════════════════════════════════════
local ESPSection = MM2Tab:Section({ Title = "ESP" })

local playerESPOn = false
local gunDropESPOn = false
local trapESPOn = false

local function getESPColor(player)
	if isMurderer(player) then
		return Color3.fromRGB(255, 50, 50),  Color3.fromRGB(200, 0, 0)
	elseif isSheriff(player) then
		return Color3.fromRGB(50, 150, 255), Color3.fromRGB(0, 100, 255)
	else
		return Color3.fromRGB(50, 255, 50),  Color3.fromRGB(0, 200, 0)
	end
end

local function applyESPToPlayer(player)
	if not playerESPOn then return end
	local char = player.Character
	if not char then return end
	local existing = char:FindFirstChild("YC_ESP")
	if existing then existing:Destroy() end
	local fill, outline = getESPColor(player)
	local h = Instance.new("Highlight")
	h.Name = "YC_ESP"
	h.Adornee = char
	h.FillColor = fill
	h.OutlineColor = outline
	h.FillTransparency = 0.45
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = char
end

local function clearAllESP()
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			local h = p.Character:FindFirstChild("YC_ESP")
			if h then h:Destroy() end
		end
	end
end

local function reloadESP()
	clearAllESP()
	for _, p in ipairs(Players:GetPlayers()) do
		applyESPToPlayer(p)
	end
end

ESPSection:Toggle({
	Title = "Player ESP",
	Desc = "Red = Murderer  |  Blue = Sheriff  |  Green = Innocent",
	Value = false,
	Callback = function(state)
		playerESPOn = state
		if state then reloadESP() else clearAllESP() end
	end
})

ESPSection:Toggle({
	Title = "Dropped Gun ESP",
	Desc = "Highlights the gun when dropped on the ground",
	Value = false,
	Callback = function(state)
		gunDropESPOn = state
	end
})

ESPSection:Toggle({
	Title = "Trap ESP",
	Desc = "Reveals murderer traps through walls",
	Value = false,
	Callback = function(state)
		trapESPOn = state
		if state then
			for _, v in ipairs(workspace:GetDescendants()) do
				if v.Name == "Trap" then v.Transparency = 0 end
			end
		end
	end
})

workspace.DescendantAdded:Connect(function(ch)
	if gunDropESPOn and ch.Name == "GunDrop" then
		local h = Instance.new("Highlight")
		h.Adornee = ch
		h.FillColor = Color3.fromRGB(255, 215, 0)
		h.OutlineColor = Color3.fromRGB(255, 215, 0)
		h.FillTransparency = 0.3
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.Parent = ch
		Notify("MM2", "Gun has been dropped!")
	end
	if trapESPOn and ch.Name == "Trap" then
		ch.Transparency = 0
		Notify("MM2", "Murderer placed a trap!")
	end
end)

-- Re-apply ESP on respawn or role change
RunService.Heartbeat:Connect(function()
	if not playerESPOn then return end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			local h = p.Character:FindFirstChild("YC_ESP")
			if not h then
				applyESPToPlayer(p)
			else
				local fill, outline = getESPColor(p)
				if h.FillColor ~= fill then
					h.FillColor = fill
					h.OutlineColor = outline
				end
			end
		end
	end
end)



-- ═══════════════════════════════════════════
-- TOOLS SECTION
-- ═══════════════════════════════════════════
local ToolsSection = MM2Tab:Section({ Title = "Tools" })

local shootOffset = 2.8
ToolsSection:Button({
	Title = "Shoot Murderer",
	Desc = "Shoot as Sheriff/Hero",
	Callback = function()
		if getLocalRole() ~= "Sheriff" then Notify("MM2", "You're not sheriff!") return end
		local murderer = findMurderer()
		if not murderer then Notify("MM2", "No murderer found.") return end
		if not LocalPlayer.Character:FindFirstChild("Gun") then
			local hum = LocalPlayer.Character:FindFirstChild("Humanoid")
			if LocalPlayer.Backpack:FindFirstChild("Gun") then
				hum:EquipTool(LocalPlayer.Backpack:FindFirstChild("Gun"))
			else Notify("MM2", "No gun!") return end
		end
		local hrp = murderer.Character:FindFirstChild("HumanoidRootPart")
		if not hrp then Notify("MM2", "Can't find murderer.") return end
		local velocity = hrp.AssemblyLinearVelocity
		local predictedPos = hrp.Position + (velocity * Vector3.new(0.75, 0.5, 0.75)) * (shootOffset / 15) + murderer.Character.Humanoid.MoveDirection * shootOffset
		local args = {CFrame.new(LocalPlayer.Character.RightHand.Position), CFrame.new(predictedPos)}
		LocalPlayer.Character:WaitForChild("Gun"):WaitForChild("Shoot"):FireServer(unpack(args))
		Notify("MM2", "Shot fired!")
	end
})

ToolsSection:Button({
	Title = "Knife Throw",
	Desc = "Throw knife at nearest player",
	Callback = function()
		if getLocalRole() ~= "Murderer" then Notify("MM2", "You're not murderer!") return end
		if not LocalPlayer.Character:FindFirstChild("Knife") then
			local hum = LocalPlayer.Character:FindFirstChild("Humanoid")
			if LocalPlayer.Backpack:FindFirstChild("Knife") then
				hum:EquipTool(LocalPlayer.Backpack:FindFirstChild("Knife"))
			else Notify("MM2", "No knife!") return end
		end
		local nearest = nil
		local closestDist = math.huge
		local hrp = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
				local dist = (hrp.Position - p.Character.HumanoidRootPart.Position).Magnitude
				if dist < closestDist then closestDist = dist nearest = p end
			end
		end
		if not nearest then Notify("MM2", "No target found.") return end
		local nearestHRP = nearest.Character:FindFirstChild("HumanoidRootPart")
		local knife = LocalPlayer.Character:FindFirstChild("Knife")
		local args = {CFrame.new(LocalPlayer.Character.RightHand.Position), CFrame.new(nearestHRP.Position)}
		knife:WaitForChild("Events"):WaitForChild("KnifeThrown"):FireServer(unpack(args))
		Notify("MM2", "Knife thrown at " .. nearest.Name)
	end
})

ToolsSection:Slider({
	Title = "Shoot Offset",
	Desc = "Prediction offset for shooting (recommended: 2.8-4)",
	Step = 0.1,
	Value = { Min = 0, Max = 10, Default = 2.8 },
	Callback = function(val) shootOffset = val end
})

ToolsSection:Button({
	Title = "Teleport to Map",
	Desc = "Teleport to a random spawn",
	Callback = function()
		local map = getMap()
		if not map then Notify("MM2", "No map loaded.") return end
		local spawns = map:FindFirstChild("Spawns")
		if not spawns then return end
		local spawnList = spawns:GetChildren()
		if #spawnList == 0 then return end
		LocalPlayer.Character:MoveTo(spawnList[math.random(1, #spawnList)].Position)
		Notify("MM2", "Teleported to map!")
	end
})

ToolsSection:Button({
	Title = "Copy Murderer Name",
	Callback = function()
		local m = findMurderer()
		if not m then Notify("MM2", "No murderer found.") return end
		if setclipboard then setclipboard(m.Name) end
		Notify("MM2", "Copied: " .. m.Name)
	end
})

ToolsSection:Button({
	Title = "Copy Sheriff Name",
	Callback = function()
		local s = findSheriff()
		if not s then Notify("MM2", "No sheriff found.") return end
		if setclipboard then setclipboard(s.Name) end
		Notify("MM2", "Copied: " .. s.Name)
	end
})

-- ═══════════════════════════════════════════
-- FLOATING BUTTONS SECTION (MM2)
-- ═══════════════════════════════════════════
local FloatSection1 = MM2Tab:Section({ Title = "Floating Buttons" })

FloatSection1:Toggle({
	Title = "Lock Button Positions",
	Desc = "Prevent floating buttons from being dragged",
	Value = false,
	Callback = function(state)
		floatLocked = state
		Notify("Floating Buttons", state and "Positions locked!" or "Positions unlocked!")
	end
})

FloatSection1:Slider({
	Title = "Button Width",
	Desc = "Resize all floating buttons width",
	Step = 5,
	Value = { Min = 80, Max = 300, Default = 160 },
	Callback = function(val)
		floatBtnW = val
		applyButtonSize(floatBtnW, floatBtnH)
	end
})

FloatSection1:Slider({
	Title = "Button Height",
	Desc = "Resize all floating buttons height",
	Step = 5,
	Value = { Min = 30, Max = 120, Default = 50 },
	Callback = function(val)
		floatBtnH = val
		applyButtonSize(floatBtnW, floatBtnH)
	end
})

FloatSection1:Toggle({
	Title = "Shoot Murderer Button",
	Desc = "Show as floating button on screen",
	Value = false,
	Callback = function(state)
		if state then
			createFloatingButton("shoot_murd", "Shoot Murd", function()
				if getLocalRole() ~= "Sheriff" then return end
				local murderer = findMurderer()
				if not murderer then return end
				if not LocalPlayer.Character:FindFirstChild("Gun") then
					local hum = LocalPlayer.Character:FindFirstChild("Humanoid")
					if LocalPlayer.Backpack:FindFirstChild("Gun") then hum:EquipTool(LocalPlayer.Backpack:FindFirstChild("Gun")) else return end
				end
				local hrp = murderer.Character:FindFirstChild("HumanoidRootPart")
				if not hrp then return end
				local velocity = hrp.AssemblyLinearVelocity
				local predictedPos = hrp.Position + (velocity * Vector3.new(0.75, 0.5, 0.75)) * (shootOffset / 15) + murderer.Character.Humanoid.MoveDirection * shootOffset
				LocalPlayer.Character:WaitForChild("Gun"):WaitForChild("Shoot"):FireServer(CFrame.new(LocalPlayer.Character.RightHand.Position), CFrame.new(predictedPos))
			end)
		else removeFloatingButton("shoot_murd") end
	end
})

FloatSection1:Toggle({
	Title = "Knife Throw Button",
	Desc = "Show as floating button on screen",
	Value = false,
	Callback = function(state)
		if state then
			createFloatingButton("knife_throw", "Throw Knife", function()
				if getLocalRole() ~= "Murderer" then return end
				if not LocalPlayer.Character:FindFirstChild("Knife") then
					local hum = LocalPlayer.Character:FindFirstChild("Humanoid")
					if LocalPlayer.Backpack:FindFirstChild("Knife") then hum:EquipTool(LocalPlayer.Backpack:FindFirstChild("Knife")) else return end
				end
				local hrp = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
				local nearest, closestDist = nil, math.huge
				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
						local dist = (hrp.Position - p.Character.HumanoidRootPart.Position).Magnitude
						if dist < closestDist then closestDist = dist nearest = p end
					end
				end
				if not nearest then return end
				local knife = LocalPlayer.Character:FindFirstChild("Knife")
				knife:WaitForChild("Events"):WaitForChild("KnifeThrown"):FireServer(CFrame.new(LocalPlayer.Character.RightHand.Position), CFrame.new(nearest.Character.HumanoidRootPart.Position))
			end)
		else removeFloatingButton("knife_throw") end
	end
})

-- ═══════════════════════════════════════════
-- UNIVERSAL TAB
-- ═══════════════════════════════════════════
local UniTab = Window:Tab({ Title = "Universal", Icon = "globe" })

local MovSection = UniTab:Section({ Title = "Movement" })

local ws = 16
MovSection:Slider({
	Title = "Walkspeed",
	Step = 1,
	Value = { Min = 1, Max = 200, Default = 16 },
	Callback = function(val)
		ws = val
		local char = LocalPlayer.Character
		if char and char:FindFirstChildOfClass("Humanoid") then
			char:FindFirstChildOfClass("Humanoid").WalkSpeed = val
		end
	end
})

local loopWS = false
MovSection:Toggle({
	Title = "Loop Walkspeed",
	Desc = "Keep walkspeed even if game resets it",
	Value = false,
	Callback = function(state)
		loopWS = state
	end
})

local fov = 70
MovSection:Slider({
	Title = "FOV",
	Step = 1,
	Value = { Min = 30, Max = 120, Default = 70 },
	Callback = function(val)
		fov = val
		TweenService:Create(Camera, TweenInfo.new(0.5, Enum.EasingStyle.Cubic), {FieldOfView = val}):Play()
	end
})

local loopFOV = false
MovSection:Toggle({
	Title = "Loop FOV",
	Desc = "Keep FOV even if game resets it",
	Value = false,
	Callback = function(state) loopFOV = state end
})

RunService.RenderStepped:Connect(function()
	if loopWS then
		local char = LocalPlayer.Character
		if char and char:FindFirstChildOfClass("Humanoid") then
			char:FindFirstChildOfClass("Humanoid").WalkSpeed = ws
		end
	end
	if loopFOV then
		Camera.FieldOfView = fov
	end
end)

local infJump = false
local infJumpConn = nil
MovSection:Toggle({
	Title = "Infinite Jump",
	Value = false,
	Callback = function(state)
		infJump = state
		if state then
			infJumpConn = UserInputService.JumpRequest:Connect(function()
				local char = LocalPlayer.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
			end)
		else
			if infJumpConn then infJumpConn:Disconnect() infJumpConn = nil end
		end
	end
})

local clip = true
local noclipConn = nil
MovSection:Toggle({
	Title = "Noclip",
	Value = false,
	Callback = function(state)
		if state then
			clip = false
			noclipConn = RunService.Stepped:Connect(function()
				if not clip and LocalPlayer.Character then
					for _, part in pairs(LocalPlayer.Character:GetDescendants()) do
						if part:IsA("BasePart") then part.CanCollide = false end
					end
				end
			end)
		else
			clip = true
			if noclipConn then noclipConn:Disconnect() noclipConn = nil end
		end
	end
})

local MiscSection = UniTab:Section({ Title = "Misc" })

local hitboxSize = 1
MiscSection:Slider({
	Title = "Hitbox Expander",
	Desc = "Expand other players hitboxes",
	Step = 1,
	Value = { Min = 1, Max = 30, Default = 1 },
	Callback = function(val)
		hitboxSize = val
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer and p.Character then
				local root = p.Character:FindFirstChild("HumanoidRootPart")
				if root then
					root.Size = Vector3.new(val, val, val)
					root.Transparency = val > 1 and 0.5 or 0
					root.CanCollide = false
				end
			end
		end
	end
})

MiscSection:Button({
	Title = "Anti AFK",
	Callback = function()
		local pl = LocalPlayer
		if getconnections then
			for _, connection in pairs(getconnections(pl.Idled)) do
				pcall(function() connection:Disconnect() end)
			end
		else
			pl.Idled:Connect(function()
				game:GetService("VirtualUser"):CaptureController()
				game:GetService("VirtualUser"):ClickButton2(Vector2.new())
			end)
		end
		Notify("Universal", "Anti AFK activated!")
	end
})

MiscSection:Button({
	Title = "Get Ping",
	Callback = function()
		Notify("Ping", math.floor(LocalPlayer:GetNetworkPing() * 1000) .. "ms")
	end
})

local TpSection = UniTab:Section({ Title = "Teleport" })

TpSection:Input({
	Title = "Teleport to Player",
	Desc = "Enter player name",
	Placeholder = "Player name...",
	Callback = function(text)
		local target = Players:FindFirstChild(text)
		if not target or not target.Character then Notify("Universal", "Player not found.") return end
		LocalPlayer.Character:FindFirstChild("HumanoidRootPart").CFrame =
			target.Character:FindFirstChild("HumanoidRootPart").CFrame + Vector3.new(0, 5, 0)
		Notify("Universal", "Teleported to " .. text)
	end
})

-- ═══════════════════════════════════════════
-- LOCK-ON TAB
-- ═══════════════════════════════════════════
local LockTab = Window:Tab({ Title = "Lock-On", Icon = "crosshair" })

local LockSection = LockTab:Section({ Title = "Lock-On" })

LockSection:Toggle({
	Title = "Lock-On",
	Desc = "Auto-detected via Knife/Gun",
	Value = false,
	Callback = function(state)
		lockState.enabled = state
		if state then
			if getLocalRole() == "Murderer" then lockState.target = getNearestByDistance()
			else lockState.target = getNearestTarget() end
			Notify("Lock-On", "ON | Role: " .. getLocalRole())
		else
			lockState.target = nil
			Notify("Lock-On", "OFF")
		end
	end
})

LockSection:Slider({
	Title = "FOV Size",
	Desc = "Lock-on field of view radius",
	Step = 5,
	Value = { Min = 20, Max = 300, Default = 70 },
	Callback = function(val) lockState.FOV = val end
})

LockSection:Button({
	Title = "Rescan Target",
	Desc = "Manually find nearest target",
	Callback = function()
		if getLocalRole() == "Murderer" then lockState.target = getNearestByDistance()
		else lockState.target = getNearestTarget() end
		if lockState.target then Notify("Lock-On", "Target found! Role: " .. getLocalRole())
		else Notify("Lock-On", "No target in FOV. Role: " .. getLocalRole()) end
	end
})

-- ═══════════════════════════════════════════
-- FLOATING BUTTONS SECTION (Lock-On)
-- ═══════════════════════════════════════════
local FloatSection2 = LockTab:Section({ Title = "Floating Buttons" })

FloatSection2:Toggle({
	Title = "Lock Button Positions",
	Desc = "Prevent floating buttons from being dragged",
	Value = false,
	Callback = function(state)
		floatLocked = state
		Notify("Floating Buttons", state and "Positions locked!" or "Positions unlocked!")
	end
})

FloatSection2:Slider({
	Title = "Button Width",
	Desc = "Resize all floating buttons width",
	Step = 5,
	Value = { Min = 80, Max = 300, Default = 160 },
	Callback = function(val)
		floatBtnW = val
		applyButtonSize(floatBtnW, floatBtnH)
	end
})

FloatSection2:Slider({
	Title = "Button Height",
	Desc = "Resize all floating buttons height",
	Step = 5,
	Value = { Min = 30, Max = 120, Default = 50 },
	Callback = function(val)
		floatBtnH = val
		applyButtonSize(floatBtnW, floatBtnH)
	end
})

FloatSection2:Toggle({
	Title = "Lock-On Button",
	Desc = "Show as floating button on screen",
	Value = false,
	Callback = function(state)
		if state then
			createFloatingButton("lockon_btn", "Lock-On: OFF", function()
				lockState.enabled = not lockState.enabled
				local btn = floatingButtons["lockon_btn"]
				if lockState.enabled then
					if getLocalRole() == "Murderer" then lockState.target = getNearestByDistance()
					else lockState.target = getNearestTarget() end
					if btn then btn.Text = "Lock-On: ON" end
					Notify("Lock-On", "ON | Role: " .. getLocalRole())
				else
					lockState.target = nil
					if btn then btn.Text = "Lock-On: OFF" end
					Notify("Lock-On", "OFF")
				end
			end)
		else removeFloatingButton("lockon_btn") end
	end
})

FloatSection2:Toggle({
	Title = "Rescan Button",
	Desc = "Show as floating button on screen",
	Value = false,
	Callback = function(state)
		if state then
			createFloatingButton("rescan_btn", "Rescan", function()
				if getLocalRole() == "Murderer" then lockState.target = getNearestByDistance()
				else lockState.target = getNearestTarget() end
				if lockState.target then Notify("Lock-On", "Target found!")
				else Notify("Lock-On", "No target in FOV.") end
			end)
		else removeFloatingButton("rescan_btn") end
	end
})

-- ═══════════════════════════════════════════
-- CONFIG MANAGER TAB
-- ═══════════════════════════════════════════
local CfgTab = Window:Tab({ Title = "Config Manager", Icon = "save" })

local CONFIG_FOLDER = "YoondaCha_Configs"
local AUTOLOAD_FILE = CONFIG_FOLDER .. "/autoload.txt"
local AFEM_POINTSAVE = "PointSaveData/AFEMConf"

local function ensureFolder()
	if not isfolder(CONFIG_FOLDER) then makefolder(CONFIG_FOLDER) end
end
local function getConfigPath(name) return CONFIG_FOLDER .. "/" .. name .. ".json" end

local function gatherAFEMData()
	local data = {}
	if not isfolder(AFEM_POINTSAVE) then return data end
	local ok, files = pcall(listfiles, AFEM_POINTSAVE)
	if not ok then return data end
	for _, f in ipairs(files) do
		local key = f:match("([^/\\]+)%.txt$")
		if key then
			local ok2, val = pcall(readfile, AFEM_POINTSAVE .. "/" .. key .. ".txt")
			if ok2 and val then data[key] = val end
		end
	end
	return data
end

local function applyAFEMData(data)
	if not data or next(data) == nil then return end
	if not isfolder("PointSaveData") then makefolder("PointSaveData") end
	if not isfolder(AFEM_POINTSAVE) then makefolder(AFEM_POINTSAVE) end
	for key, val in pairs(data) do
		pcall(writefile, AFEM_POINTSAVE .. "/" .. key .. ".txt", tostring(val))
	end
	Notify("Config", "AFEM settings restored!")
end

local function gatherFloatingButtonPositions()
	local data = {}
	for id, btn in pairs(floatingButtons) do
		data[id] = {
			text = btn.Text,
			px = btn.Position.X.Scale,
			pxo = btn.Position.X.Offset,
			py = btn.Position.Y.Scale,
			pyo = btn.Position.Y.Offset,
		}
	end
	return data
end

local function gatherAllSettings()
	return {
		lockFOV = lockState.FOV,
		walkspeed = ws,
		fov = fov,
		floatBtnW = floatBtnW,
		floatBtnH = floatBtnH,
		floatLocked = floatLocked,
		afemData = gatherAFEMData(),
		floatingButtons = gatherFloatingButtonPositions(),
	}
end

local function applyAllSettings(data)
	if data.lockFOV then lockState.FOV = data.lockFOV end
	if data.walkspeed then ws = data.walkspeed end
	if data.fov then
		fov = data.fov
		TweenService:Create(Camera, TweenInfo.new(0.5), {FieldOfView = data.fov}):Play()
	end
	if data.floatBtnW then floatBtnW = data.floatBtnW end
	if data.floatBtnH then floatBtnH = data.floatBtnH end
	if data.floatLocked ~= nil then floatLocked = data.floatLocked end
	applyButtonSize(floatBtnW, floatBtnH)
	if data.afemData then task.delay(0.5, function() applyAFEMData(data.afemData) end) end
	if data.floatingButtons then
		task.delay(1, function()
			for id, saved in pairs(data.floatingButtons) do
				local btn = floatingButtons[id]
				if btn then
					btn.Position = UDim2.new(saved.px, saved.pxo, saved.py, saved.pyo)
				end
			end
		end)
	end
end

local function listConfigs()
	ensureFolder()
	local ok, files = pcall(listfiles, CONFIG_FOLDER)
	if not ok then return {} end
	local names = {}
	for _, f in ipairs(files) do
		local name = f:match("([^/\\]+)%.json$")
		if name then table.insert(names, name) end
	end
	return names
end

local function saveConfig(name)
	ensureFolder()
	local ok, err = pcall(function()
		writefile(getConfigPath(name), HttpService:JSONEncode(gatherAllSettings()))
	end)
	if ok then Notify("Config", "Saved: " .. name)
	else Notify("Config", "Save failed!") end
end

local function loadConfig(name)
	ensureFolder()
	local path = getConfigPath(name)
	if not isfile(path) then Notify("Config", "Not found: " .. name) return end
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
	if ok and data then
		applyAllSettings(data)
		getgenv().YC_CurrentConfig = name
		Notify("Config", "Loaded: " .. name)
	else Notify("Config", "Load failed!") end
end

local function deleteConfig(name)
	ensureFolder()
	if isfile(getConfigPath(name)) then
		delfile(getConfigPath(name))
		if getgenv().YC_CurrentConfig == name then getgenv().YC_CurrentConfig = "" end
		Notify("Config", "Deleted: " .. name)
	end
end

local function getAutoLoad()
	ensureFolder()
	if not isfile(AUTOLOAD_FILE) then return nil end
	local name = readfile(AUTOLOAD_FILE)
	return (name and name ~= "") and name or nil
end

local selectedIndex = 1
getgenv().YC_CurrentConfig = ""

local CfgSection = CfgTab:Section({ Title = "Config Manager" })

CfgSection:Paragraph({
	Title = "How to use",
	Desc = "Create a new config, then save it. Use << Prev / Next >> to navigate between configs. Saves AFEM favorites, floating button positions, and button sizes.",
})

CfgSection:Button({
	Title = "New Config",
	Desc = "Create a new config with current settings",
	Callback = function()
		local name = "Config_" .. os.time()
		getgenv().YC_CurrentConfig = name
		saveConfig(name)
		local configs = listConfigs()
		for i, n in ipairs(configs) do if n == name then selectedIndex = i break end end
	end
})

CfgSection:Button({
	Title = "Save Current",
	Desc = "Overwrite the currently selected config",
	Callback = function()
		local name = getgenv().YC_CurrentConfig
		if not name or name == "" then
			name = "Config_" .. os.time()
			getgenv().YC_CurrentConfig = name
		end
		saveConfig(name)
	end
})

CfgSection:Button({
	Title = "<< Prev Config",
	Callback = function()
		local configs = listConfigs()
		if #configs == 0 then Notify("Config", "No configs saved.") return end
		selectedIndex = selectedIndex - 1
		if selectedIndex < 1 then selectedIndex = #configs end
		local al = getAutoLoad()
		local tag = (al == configs[selectedIndex]) and " [AUTO]" or ""
		Notify("Config", "[" .. selectedIndex .. "/" .. #configs .. "] " .. configs[selectedIndex] .. tag)
	end
})

CfgSection:Button({
	Title = "Next Config >>",
	Callback = function()
		local configs = listConfigs()
		if #configs == 0 then Notify("Config", "No configs saved.") return end
		selectedIndex = selectedIndex + 1
		if selectedIndex > #configs then selectedIndex = 1 end
		local al = getAutoLoad()
		local tag = (al == configs[selectedIndex]) and " [AUTO]" or ""
		Notify("Config", "[" .. selectedIndex .. "/" .. #configs .. "] " .. configs[selectedIndex] .. tag)
	end
})

CfgSection:Button({
	Title = "Load Selected",
	Desc = "Load the currently selected config",
	Callback = function()
		local configs = listConfigs()
		if #configs == 0 then Notify("Config", "No configs saved.") return end
		loadConfig(configs[selectedIndex])
	end
})

CfgSection:Button({
	Title = "Delete Selected",
	Callback = function()
		local configs = listConfigs()
		if #configs == 0 then Notify("Config", "No configs.") return end
		deleteConfig(configs[selectedIndex])
		selectedIndex = 1
	end
})

CfgSection:Button({
	Title = "Set AutoLoad",
	Desc = "Auto-load selected config on execute",
	Callback = function()
		local configs = listConfigs()
		if #configs == 0 then Notify("Config", "No configs saved.") return end
		ensureFolder()
		writefile(AUTOLOAD_FILE, configs[selectedIndex])
		Notify("Config", "AutoLoad set: " .. configs[selectedIndex])
	end
})

CfgSection:Button({
	Title = "Clear AutoLoad",
	Callback = function()
		ensureFolder()
		writefile(AUTOLOAD_FILE, "")
		Notify("Config", "AutoLoad cleared.")
	end
})

CfgSection:Button({
	Title = "List All Configs",
	Callback = function()
		local configs = listConfigs()
		if #configs == 0 then Notify("Config", "No configs saved.") return end
		local al = getAutoLoad() or "None"
		Notify("Config", #configs .. " configs | AutoLoad: " .. al .. " | " .. table.concat(configs, ", "))
	end
})

-- ═══════════════════════════════════════════
-- AUTO LOAD ON EXECUTE
-- ═══════════════════════════════════════════
task.delay(3, function()
	local al = getAutoLoad()
	if al then
		Notify("Config", "AutoLoading: " .. al)
		loadConfig(al)
	end
end)
