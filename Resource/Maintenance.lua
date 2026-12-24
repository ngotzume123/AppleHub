local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")

-- Kết thúc: 07:00 ngày 25/12/2026 giờ VN (= 00:00 UTC)
local END_TIME = DateTime.fromUniversalTime(2026, 12, 25, 0, 0, 0).UnixTimestamp

if os.time() >= END_TIME then
	return false -- hết bảo trì
end

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "MaintenanceNotice"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999

-- Executor: gethui/CoreGui. Studio/game thường: PlayerGui
local ok = pcall(function()
	gui.Parent = (gethui and gethui()) or CoreGui
end)
if not ok then
	gui.Parent = player:WaitForChild("PlayerGui")
end

local old = gui.Parent:FindFirstChild("MaintenanceNotice")
if old and old ~= gui then
	old:Destroy()
end

local card = Instance.new("Frame")
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.new(0.9, 0, 0, 260)
card.BackgroundColor3 = Color3.fromRGB(24, 30, 44)
card.Parent = gui
Instance.new("UICorner", card).CornerRadius = UDim.new(0, 12)

local limit = Instance.new("UISizeConstraint", card)
limit.MaxSize = Vector2.new(420, 260)

local stroke = Instance.new("UIStroke", card)
stroke.Color = Color3.fromRGB(255, 190, 60)
stroke.Thickness = 2

local function label(text, y, h, size, color, font)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.new(0, 16, 0, y)
	l.Size = UDim2.new(1, -32, 0, h)
	l.Font = font or Enum.Font.Gotham
	l.Text = text
	l.TextSize = size
	l.TextColor3 = color or Color3.fromRGB(230, 232, 240)
	l.TextWrapped = true
	l.Parent = card
	return l
end

local yellow = Color3.fromRGB(255, 190, 60)
label("BẢO TRÌ / MAINTENANCE", 16, 26, 20, yellow, Enum.Font.GothamBold)
label("Hệ thống đang bảo trì đến 07:00 ngày 24/12 (giờ Việt Nam). Vui lòng quay lại sau.", 52, 44, 15)
label("We are under maintenance until 7:00 AM, Dec 24 (Vietnam time, UTC+7). Please come back later.", 102, 44, 15)
local timer = label("", 154, 36, 30, yellow, Enum.Font.GothamBold)

local close = Instance.new("TextButton")
close.Position = UDim2.new(0, 16, 1, -52)
close.Size = UDim2.new(1, -32, 0, 36)
close.BackgroundColor3 = yellow
close.TextColor3 = Color3.fromRGB(24, 30, 44)
close.Font = Enum.Font.GothamBold
close.TextSize = 15
close.Text = "Đã hiểu / OK"
close.Parent = card
Instance.new("UICorner", close).CornerRadius = UDim.new(0, 8)
close.Activated:Connect(function()
	gui:Destroy()
end)

local scale = Instance.new("UIScale", card)
scale.Scale = 0.85
TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()

task.spawn(function()
	while gui.Parent do
		local left = math.max(0, END_TIME - os.time())
		timer.Text = string.format("%02d:%02d:%02d", left // 3600, left % 3600 // 60, left % 60)
		if left == 0 then
			timer.Text = "Đã xong / We're back"
			task.wait(3)
			gui:Destroy() -- tự tắt
			break
		end
		task.wait(1)
	end
end)

return true -- đang bảo trì
