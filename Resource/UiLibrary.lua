-- APPLEHUB_LIBRARY_V1
local Library = {
    AppleHubLibraryVersion = 1,
    SoundVolume = 0.8, SoundEnabled = true,
    SoundAssets = {
        open = "rbxassetid://12221990", close = "rbxassetid://12221990", notify = "rbxassetid://12221990",
        toggleOn = "rbxassetid://12221967", toggleOff = "rbxassetid://12221967",
        slider = "rbxassetid://12221967", preview = "rbxassetid://12221990",
    },
}
local soundTuning = {
    open = { 0.64, 0.91 }, close = { 0.45, 0.73 }, notify = { 0.36, 1.10 },
    toggleOn = { 0.32, 1.23 }, toggleOff = { 0.31, 0.97 }, slider = { 0.20, 1.32 }, preview = { 0.70, 1.0 },
}
local sfxPool, lastSfx = {}, {}

local function soundId(value)
    if type(value) == "number" then value = tostring(value) end
    if type(value) ~= "string" then return nil end
    if value:match("^%d+$") then return "rbxassetid://" .. value end
    if value:match("^rbxassetid://%d+$") or value:match("^rbxasset://sounds/[%w_./%-]+$") then return value end
    return nil
end

function Library:SetSoundEnabled(enabled)
    self.SoundEnabled = enabled == true
    if not self.SoundEnabled then
        for _, sound in pairs(sfxPool) do sound:Stop() end
    end
end

function Library:SetSoundVolume(volume)
    local n = tonumber(volume)
    if n and n == n then self.SoundVolume = math.clamp(n, 0, 1) end
end

function Library:SetSoundAsset(name, asset)
    local id = soundId(asset)
    if not soundTuning[name] or (asset ~= false and not id) then return false end
    self.SoundAssets[name] = id or false
    return true
end

local function getSfx(name)
    local tuning = soundTuning[name]
    local id = soundId(Library.SoundAssets[name])
    if not id or not tuning then return nil end
    local sound = sfxPool[name]
    if not sound or not sound.Parent then
        sound = Instance.new("Sound")
        sound.Name = "NierUI_" .. name
        sound.Parent = game:GetService("SoundService")
        sfxPool[name] = sound
    end
    if sound.SoundId ~= id then sound:Stop(); sound.SoundId = id end
    sound.Volume = Library.SoundVolume * tuning[1]
    sound.PlaybackSpeed = tuning[2]
    return sound
end

function Library._sfx(name)
    if not Library.SoundEnabled or Library.SoundVolume <= 0 then return end
    local moment = os.clock()
    if moment - (lastSfx[name] or -100) < (name == "slider" and 0.085 or 0.035) then return end
    local sound = getSfx(name)
    if not sound then return end
    lastSfx[name] = moment
    sound:Stop()
    sound.TimePosition = 0
    sound:Play()
end

function Library:PreloadSounds()
    if self._preloadingSounds then return end
    self._preloadingSounds = true
    task.defer(function()
        pcall(function()
            local sounds = {}
            for name in pairs(soundTuning) do
                local sound = getSfx(name)
                if sound then table.insert(sounds, sound) end
            end
            if #sounds > 0 then game:GetService("ContentProvider"):PreloadAsync(sounds) end
        end)
        self._preloadingSounds = nil
    end)
end

local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
assert(LocalPlayer, "[NierLibrary] Run this as a LocalScript.")
local playerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Shared device preference. Keep false distinct from an unanswered question.
local AppleHubCarPreference = {
    attribute = "AppleHubCarIntroPreference_v2",
    folder = "NIER_Settings",
    file = "NIER_Settings/AppleHubCarIntroPreference.json",
}
function AppleHubCarPreference.read()
    local value = playerGui:GetAttribute(AppleHubCarPreference.attribute)
    if type(value) == "boolean" then return value end
    if type(readfile) ~= "function" then return nil end
    local ok, data = pcall(function()
        if type(isfile) == "function" and not isfile(AppleHubCarPreference.file) then return nil end
        return game:GetService("HttpService"):JSONDecode(readfile(AppleHubCarPreference.file))
    end)
    if ok and type(data) == "table" and data.version == 1 and type(data.enabled) == "boolean" then
        playerGui:SetAttribute(AppleHubCarPreference.attribute, data.enabled)
        return data.enabled
    end
    return nil
end
function AppleHubCarPreference.write(value)
    if type(value) ~= "boolean" then return false end
    playerGui:SetAttribute(AppleHubCarPreference.attribute, value)
    if type(writefile) ~= "function" then return false end
    local ok = pcall(function()
        if type(isfolder) == "function" and not isfolder(AppleHubCarPreference.folder) and type(makefolder) == "function" then
            makefolder(AppleHubCarPreference.folder)
        elseif type(isfolder) ~= "function" and type(makefolder) == "function" then
            pcall(makefolder, AppleHubCarPreference.folder)
        end
        writefile(AppleHubCarPreference.file, game:GetService("HttpService"):JSONEncode({version=1, enabled=value}))
    end)
    return ok
end

local NIER_REVISION = 19
local HUB_WINDOW_ID = "AppleHub_NIER_UI"
local HUB_TITLE = "APPLE CAT HUB | NEXT GEN"
local function brandKey(value)
    if type(value) ~= "string" then return "" end
    return (value:lower():gsub("[%s_%-]", ""))
end
local function isHubBrand(key)
    return key == "applehub" or key == "applecathub"
end
local function isHubWindowId(value)
    local key = brandKey(value)
    if key:sub(-6) == "nierui" then key = key:sub(1, -7) end
    return isHubBrand(key)
end
local function resolveWindowBrand(windowName, windowId)
    local defaultTitle = windowName == nil or (type(windowName) == "string" and windowName:match("^%s*$") ~= nil)
    local brandedTitle = isHubBrand(brandKey(windowName))
    local brandedId = isHubWindowId(windowId)
    local missingId = type(windowId) ~= "string" or windowId:match("^%s*$") ~= nil
    if brandedId or (missingId and (defaultTitle or brandedTitle)) then
        windowId = HUB_WINDOW_ID
    end
    if defaultTitle or brandedTitle then windowName = HUB_TITLE end
    return windowName, windowId
end
local function hasHubMarker(root)
    for name, enabled in pairs(root:GetAttributes()) do
        if enabled == true then
            local key = brandKey(name)
            if key:sub(-10) == "nierwindow" and isHubBrand(key:sub(1, -11)) then return true end
        end
    end
    return false
end
local ownedGui, duplicateListener
local function retireWindow(window)
    window.Enabled = false
    local close = window:FindFirstChild("NierShutdown")
    if close and close:IsA("BindableEvent") then pcall(function() close:Fire() end) end
    if window.Parent then window:Destroy() end
end
local function mountOwnedGui(windowId)
    local identity = type(windowId) == "string" and windowId:gsub("[^%w_%-]", "_") or "NIER_UI"
    if identity == "" then identity = "NIER_UI" end
    local isHub = identity == HUB_WINDOW_ID
    local function matches(root)
        if not root:IsA("ScreenGui") then return false end
        if root.Name == identity or root:GetAttribute("NierWindowId") == identity then return true end
        if isHub and (isHubWindowId(root.Name)
            or isHubWindowId(root:GetAttribute("NierWindowId"))
            or hasHubMarker(root)) then return true end
        return false
    end
    if ownedGui and ownedGui.Parent then retireWindow(ownedGui) end
    for _, root in ipairs(playerGui:GetChildren()) do
        if matches(root) then retireWindow(root) end
    end
    local gui = Instance.new("ScreenGui")
    gui.Name = identity
    gui:SetAttribute("NierWindowId", identity)
    gui:SetAttribute("NierWindow", true)
    gui:SetAttribute("NierRevision", NIER_REVISION)
    if isHub then
        gui:SetAttribute("AppleHubNierWindow", true)
        gui:SetAttribute("AppleHubBuild", "APPLEHUB_NIER_1")
    end
    gui.ResetOnSpawn = false
    ownedGui = gui
    gui.Parent = playerGui
    local listener = playerGui.ChildAdded:Connect(function(root)
        if root == gui or not gui.Parent or not matches(root) then return end
        if (tonumber(root:GetAttribute("NierRevision")) or 0) > NIER_REVISION then return end
        root.Enabled = false
        task.defer(function()
            if gui.Parent and root.Parent == playerGui then retireWindow(root) end
        end)
    end)
    duplicateListener = listener
    task.delay(30, function()
        if gui.Parent and not gui:GetAttribute("NierReady") then
            listener:Disconnect()
            gui:Destroy()
        end
    end)
    return gui
end

local CarBodyBytes = 228136
local CarBody = [=[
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
B9Euqh5jXNzeBK2dA4gnsHTtrfB10xqfQb+TExF4NbVJ8L1p0S+vFtGGZM+2L+H8iz0/dUzcv7GvscoU3fb0rPZVVCZffD1ZpvxIwi363Cnt
Ql/sUrRusyXiJ5ZMu4OXqUfiw6t6WffVpefaFaTzQX9BhEX1uqGpIH5rN8zV8Wof4OdoytVRQIjHwc7Pbjl9hR35yuvDcGTi7TtY933DtuIc
d5eJkK7c8HF+TuzRBk/K/hsw7jz5eN+upHTJ3Fdug3ZDINqr7bbZjoymwAqHox2TRSgl7r6LZiFsK1/2m+morjyrH9I2ijCEAHzysq53vVbs
c989kf7I+YVEnCGiyE8u49BJ94M1uroAvsmk1JN+BKa8lgCGA7Shk5elPAXs1TJ5bgJdE748rSvpz5L77WpUhZn2ap7m6DGOgiDqdpnqQn0k
zrN+UdtpzUADBuA7tzo3ab2UV9eIbh3GZNS4z7d3s0GEmJd/Fc1FFS8+v5tG0tHwapc5n2QVKQi+MVA32CePn590lISPlnvxHoBsJF2A5iV8
JADWf7lDAHWaxgMhNDm4FzBV8f9lc8bbNIKsMzioO9AdVFQbVypsACU4iznWzGPU9j1z+D+Oyw/qknPvRyuAD0fmajkhI/HEkuUAiQCQAJ1K
vFOJd+5U4p1KrMT9VKIQMcZ+KhHEUBqyn0rcERo37KcS91OJ+6nE/VTifoCwHCGh4YjJfnqcIFKjEntMIKJiP5XYQoVUSIUUjiIuQiqkQopG
DQ2pkAqpkJoxHgipkAqpkAqpCkdWhFRIhVRIRRgNhFRIfRhFJaMNbfwx4+JjRJIcMy4zLTQjHyaSgLBqCoQokRSUdpAYyLBMMS8aJAkwfTMw
ZESURCQHMCGmGK+EQNLIaIlZQFMivcCUjCsG0IxSlAiQWMAIqJEWSi5CSjlIDH6gKHmgMcrMuLx0mC50Ix4sI4cc6T3a2vc2u+5tdt23HhmQ
3tZyrpvt7fx7W2xt8Apd3Cu7wbW3v52LzU3lOJ17uj5N91zfXPe8mV5LPM1N5Tj3dILr0/T6Zs/cVI5zT9PrnjfXp+ncVI4nmHuam8rxaW56
3fNmen267nkzvT7NTeU4nXuam8rxaW56fZruub65U4l3KvFOJVbiAeDa22J/O/c2u+5bj6S3tZzr3mY7/94WWxuU3RV6oSC2uLhXdoNrbzsX
+9vb7Lq1HOk92tr3Nrvu/HtbbG1Qdlfo4l7ZDa697Vzsb2+z6771SHpby9nb7Lrz722xtUHZXaGLe2U3uPa2c7G/vc2uW8uR3qOt/bq32c6/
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
03H6823dxK4iIv8i7To7SpD4bCMhp+e0HQm2HR3H8e06a88R4l6iPWvjbCPeNdpfta8dCY5oO6PHoSYiz9XQtC4iT/NB+w0Qor3HBojQ3nP2
GtdSksWTlqfxoJ19i6tBPWecxrOOBL/12aAzPHzoO3huJmPrWh0aQyur6fzsZodRNtYB70UGDmNlGp7Bxckw3LX42Fn8QhfsFlaosIAiLO8M
nKyEE/i9JKNOU4l5zr8e/KbmuwS2mDR3A+fvgIVNqPk3foUNRnPN3v0MG8yaZ3YJk+imb68Tw5wNpveWbc7X14qJv2TzPb0mc6m3x9iGlV9z
J9mQlkejh9dkGK+m0u55jW2G8mmOp6UZHV85+Tu7hmw8Gkq7b2nsMpRbtHQZx5+ZrNt2RU7WXUpkjiA5Zdv1uo6MvCTdtmtCnzHzSEi6z03I
FMwcMm4uY6BwR8jLZclYVX8sczksGSvDHxvjGO94pZFKvjqjIpVbucoXFE+miuIX4aIoTrmUMYhQLuVBjoB4MY8ClyFYPfHwT6DkBg9uiHi4
bdYWK1sx+CGYLdY260/C3LBBXmD4wi3WnYAh/BAnGWrB+wqbfAihkSY5SsH/CJkgGFzCJCNIcMHBJUeCIBsQVPKWD0j9i5dK6l68SF7EQJ4K
PPIigEaectTe/95eRCpPee9HQOpdvED+JiBLnc/7IUEy1NP79vIAAefjkp2errcnoOlc8O72I8dOv9N7D7fclNfmlbuzS9x6PDfZHc8t3+F4
znaP23EecP6W2+n4DqYM1+14hpO+Ra7tOZZcC9tS7n5OS9ahIwNgepa6s+XISgGUlTVaQ9zkVCOnBYibTnkmp6HFTfGZIQZomUYcf4jBZKYx
Iz48I8uA4+4lI7OMGHGXyUyMfMYUL5mBzGctIZvFS0qHfMxmAOIkDa0h7pgb5w4bYqTewCFu7laH+AiJQ8w1KoqPtD7ERkNcHmKioqwMIh7q
pomBRnDFQkQf4qEYKA56bbyNhUR0xUG0XiFee9l4CyJ/nTYGeqwJr8/Wdp32j+xnS4D9z2P/GkbisLJfWeyvj+1Opgi7KyzYX1tZ74pCxVtV
V5z4KqtYZnHV7uRPyVbcz6qKq6ai3k8LF0/tUzZ2U1QW+cXpS2GUld4UiCzDeJ+XnlQJ1Zc2Jbl7oMy/tFVpedx0fJZvFi+5avBlNr0eYrZF
2bwA9iDhN984Evbhm38dG/sQ8d9RxB4zinjGxR4Tej6LiqGP/UbPRRXJ9OOb6xFF/OJia4Z+zxMVe/Pxd/R8DGJnLj5PqJgnwulNPIVgm815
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
wEDrZ/SoVrb9c9CLPnRle+hRHfTUP1/K1Ev9c0waxvOkGDAVM+ajLuqeXKN/e2cpV887H+qearBfnn86qHdiPxqbZ887feI/9tNz5546uUbf
6ZzeaWfnLJ1vOqZnCpO0c67pmY6J+fZSNb90Sq+0ZqVrbumVTinOypH0SXksY3LjcF7STp7zkQ7JzUo+uiN2gbeSbe6oEdu12TWNzojrVs03
z+iaTIcm84uuyMblE83NYf7yiPpSvkO3jJNL9/huyJLfNs2MD7qhF2I4vU3zQif0QW684kWaB+iC2C1G+uKVD3RAfevn538YRZteHz98u9fn
lHyCbff0TsmHSeQ5n5NhKgG8vpv8UgnQ9Z0kHFUd0HN2LKmCqV+q2nVN13NpmE23aBYtx2ZNTeFabk316riGaxZlGA1XqsGt3/iM2qUKULl6
RatoNyaDpm51im5rFGB4jNzOlegTLCZu5ZqtTXSJLnBNokO0CPbSpUe0iA7BpQDotqnoNRDMpW1T9Ideaw+RHKlqqVlqgO7Qas2BHyHVK6wx
sgagXm0YI+MsWFSr3pCGhR3VVGmdga/saGvoDI2Bq6zohi6qvtAWugIjN66pRuuz5kZm3FNNoSf0mRReDLWfZW3Gi1P207PNHih6LqkHLYFK
4o4S1REg8BQp6xmqH5Ttpy5rB93AitB6aga9oBXwEyfLqbMVJNhOTZ2AbNNmQtDNTVZTk3X3L431gRZbI/AhG1raSmMtlgVmKTX32gZYSZLl
jNQFwiJpdljKSIYsJM0mkB7Z3EdqD+h620aO+gtscxup/dVqbweCBbhSySQtOTZVkiRtBsL1VmMgMLMyx6X6rwBDbjYIkQg0L3JRmeSMy/J7
d1db0p9VXlva8M+jdke0CsNpanQGbxeUfdINyO0nDsAsP2ipzDPC1ZWqpEbL2G3hv4UOOAaFOFwQULEifZW1aIe9Ix03CPULV31QSQpKM4k4
FkY+meDAqdqqzxrNnxkMLag22FDv04lvlvbmQ42+tqrlSnPwpN5kX7P230MtYJthuooZ0VtcVU1hwu+pG514Rf6gLerliI6OvTPoS7wLnaWr
3SQlGhdkXVBPazaRyRgh9AAOJUyEhodntQ1lIw01c1pGNOdbKqXEJO9yTtboXWxjM73R8VxJgw5j5S0QthQEk0KmFv3aYIHGWf+Z8vPHFuJp
S/Egb882QS27NG8xtzNbO9v857mgTM6S+tGczUJFl5vD9qzmPrub1zM5p1D7UOa52HjP2x1pU6f2SVTviO85cKHVfNOQy5S2Z+BDPuvps54J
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
]=]
local BodyCenter = Vector3.new(0.0000000, 0.8746635, -0.0238670)
local CarLEDBytes = 3612
local CarLED = [=[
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
]=]
local LEDCenter = Vector3.new(0.0000000, 0.8956411, 0.0370110)
local CarAtlasBytes = 1048576
local CarAtlas = [=[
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
JDmS5cbEMZSf+BzMlEVPZYLvA/HnV5okL56fKPYKjOCcIVd/A5RShZjgogVNPEPAeQzfPYKEBTxNMMv1P8D/7mwFwPlgPY9tOPkY8kKiTrCB
H15M/gf49z7eUmDreVUDxnuKBBuDQJoPVGqIVW3/Af5dn67nOnWOYeYDcsQRPH3d+0P6H+AfHZ0iFgwCvKrGuNdzKAcnybEP8OriTsDt8fKG
EXP/A/w7WpGgTgTreUYGxuJTpB0+UPt7IP8D/IMdcgfZP4b0bWriJElBhTn5VyOg+v8m/wP8O/r8JpP9Qj6G4H2kcwzB6xEkOqIiKE64sKz9
D/DvaMJ6rvRj+DM+hqL5jsgIbN0/7X+A/w1XQ3wQPw1GFceQ/E/R5scwgGbTjiBCQt3/AP+OZz7nW1ksfZk2LvAPnmOYvqd/jo4AopAZFhX+
B/h3PFFNemk979U/hpT45jcCkXx8CIrAj2784MDpf4B/P9whkIRaz7NA/APF0DqGtg+zjcgZgY7g7kL7j/of4D//elLxmnne0j+Gq3YMJxhw
/AhuN5QbBAr8D/Dv/vl+zFL/f1iuhhxDiMQRsGEMjf4ESS9wSl7oDfgP8I//2o7kGMIAs2GfIsYwex8B8iMgewDimGK39D/AP/pFxTAYiJ6n
OYbv7QO4mD/+jyHyR0AtOuzA6n+Af7sM8J3bm6s3Xs5wQT2jOYb58ROQEuyLFWJD/wP8o939wR30XY3hJOFf+2Mo8R8CSCMg3ADifqE16z/A
Pw2dCbwJABATGoCeqOAPgbbJR9ryMhAMAoXg/0cIfoaBGJj+/Z87VzgOnIH+/fenf3/96d+f/vr3p7/+/e1P//31139//fXPn3/99def/v31
t39//enfH/31709//fvbX//+9Ndff/31319//fXXn/7660///vrbv7/+9O9Pf/3721///vTXX3/96a+//vrvr7/++utPf+s/gON/gP8aPhle
h39wDLOhfxARYwgu0z/3At1l/9ppOoZz6gC6/wH+K67nE5gJ/9CbMRH6g3ewnjNP9gd7cgw/DfSHj8As9IdlbT1PjwYg/Q/w/485Fx5D/2YA
0v8A/z+YY/QkiSn0DzqYReAxtBfwD/JFCrQfDED+H+B/88E39+h6nnrnf8acrMCP4Wx5AJ3/Af5r5uibM0THfZKkrQ5A9B/gX/DnJAUAAICA
WAAAEvj//3/1D/379+/fv3///v379++vf//+7buB/v379+/ff//+/fn779+/f//+6+ED/P3379+/f//+/fvv379///79+/fv379///379+/f
v3///uWrgv799+/fv3///v379+/fX//+/fv379+/f//+/fvr379/f/7++/fv379/f/379+/fv3///v35+38+Jkh/EZTHCsJfBvz92/+//yRV
AAAAAgD9C3roXwEgooLXow==
]=]

local EmbeddedCar = { state = "new", wanted = false }
local CarPreference = { Name = "NierCarPreference_v1", Legacy = "NierCarSessionPreference_v1" }
function CarPreference.remote()
    local remote = game:GetService("ReplicatedStorage"):FindFirstChild(CarPreference.Name)
    return remote and remote:IsA("RemoteEvent") and remote or nil
end
function CarPreference.flush()
    if type(CarPreference.pending) ~= "boolean" then return end
    local remote = CarPreference.remote()
    if remote then
        local value = CarPreference.pending
        local ok = pcall(function() remote:FireServer(value) end)
        if ok and CarPreference.pending == value then CarPreference.pending = nil end
    end
end
function CarPreference.persist(value)
    CarPreference.pending = value == true
    CarPreference.flush()
end

local function decodeCarData(service, encoded, requiredBytes)
    local compressed = service:Base64Decode(buffer.fromstring((encoded:gsub("%s", ""))))
    local algorithm = Enum.CompressionAlgorithm.Zstd
    assert(service:GetDecompressedBufferSize(compressed, algorithm) == requiredBytes, "Unexpected model payload size")
    local raw = service:DecompressBuffer(compressed, algorithm)
    assert(buffer.len(raw) == requiredBytes, "Model payload mismatch")
    return raw
end

local function disposeCar(model, objects)
    if model then model:Destroy() end
    for _, obj in ipairs(objects or {}) do pcall(function() obj:Destroy() end) end
end

function EmbeddedCar.release()
    EmbeddedCar.wanted = false
    if EmbeddedCar.state ~= "building" then
        disposeCar(EmbeddedCar.model, EmbeddedCar.objects)
        EmbeddedCar.model, EmbeddedCar.objects, EmbeddedCar.state = nil, nil, "new"
    end
end

function EmbeddedCar.start()
    EmbeddedCar.wanted = true
    if EmbeddedCar.state ~= "new" then return end
    EmbeddedCar.state = "building"
    task.spawn(function()
        local model, objects = nil, {}
        local deadline = os.clock() + 20
        local function checkWanted()
            if not EmbeddedCar.wanted or not ownedGui.Parent then error("cancelled", 0) end
            if os.clock() >= deadline then error("Car build timed out", 0) end
        end
        local ok, result = pcall(function()
            checkWanted()
            local assetService = game:GetService("AssetService")
            local encoding = game:GetService("EncodingService")
            model = Instance.new("Model")
            model.Name = "EmbeddedNierCar"
            local textureSize = Vector2.new(512, 512)
            local atlas = assert(assetService:CreateEditableImage({ Size = textureSize }), "EditableImage memory unavailable")
            table.insert(objects, atlas)
            local rgba = decodeCarData(encoding, CarAtlas, CarAtlasBytes)
            assert(buffer.len(rgba) == 512 * 512 * 4, "Invalid embedded texture")
            atlas:WritePixelsBuffer(Vector2.new(0, 0), textureSize, rgba)
            local texture = Content.fromObject(atlas)
            local frameCPU = os.clock()
            local function yieldForFrame()
                if os.clock() - frameCPU > 0.004 then task.wait(); checkWanted(); frameCPU = os.clock() end
            end
            local function part(encoded, byteCount, name, center)
                local mesh = assert(assetService:CreateEditableMesh(), "EditableMesh memory unavailable")
                table.insert(objects, mesh)
                local data = decodeCarData(encoding, encoded, byteCount)
                local nv, nt, nn, nf = buffer.readu16(data, 0), buffer.readu16(data, 2), buffer.readu16(data, 4), buffer.readu16(data, 6)
                local v, u, n = table.create(nv), table.create(nt), table.create(nn)
                local o = 8
                for i = 1, nv do
                    v[i] = mesh:AddVertex(Vector3.new(buffer.readi16(data, o) / 4096, buffer.readi16(data, o + 2) / 4096, buffer.readi16(data, o + 4) / 4096))
                    o += 6
                    if i % 128 == 0 then yieldForFrame() end
                end
                for i = 1, nt do
                    u[i] = mesh:AddUV(Vector2.new(buffer.readu16(data, o) / 65535, buffer.readu16(data, o + 2) / 65535))
                    o += 4
                    if i % 128 == 0 then yieldForFrame() end
                end
                for i = 1, nn do
                    n[i] = mesh:AddNormal(Vector3.new(buffer.readi8(data, o) / 127, buffer.readi8(data, o + 1) / 127, buffer.readi8(data, o + 2) / 127))
                    o += 3
                    if i % 128 == 0 then yieldForFrame() end
                end
                for i = 1, nf do
                    local face = mesh:AddTriangle(v[buffer.readu16(data, o) + 1], v[buffer.readu16(data, o + 2) + 1], v[buffer.readu16(data, o + 4) + 1])
                    mesh:SetFaceUVs(face, { u[buffer.readu16(data, o + 6) + 1], u[buffer.readu16(data, o + 8) + 1], u[buffer.readu16(data, o + 10) + 1] })
                    mesh:SetFaceNormals(face, { n[buffer.readu16(data, o + 12) + 1], n[buffer.readu16(data, o + 14) + 1], n[buffer.readu16(data, o + 16) + 1] })
                    o += 18
                    if i % 96 == 0 then yieldForFrame() end
                end
                local resultPart = assetService:CreateMeshPartAsync(Content.fromObject(mesh), {
                    CollisionFidelity = Enum.CollisionFidelity.Box,
                    RenderFidelity = Enum.RenderFidelity.Precise,
                })
                resultPart.Parent = model
                checkWanted()
                resultPart.Name = name
                resultPart.CFrame = CFrame.new(center)
                resultPart.Anchored, resultPart.CanCollide, resultPart.CanTouch, resultPart.CanQuery = true, false, false, false
                resultPart.TextureContent = texture
                resultPart.DoubleSided = true
            end
            part(CarBody, CarBodyBytes, "NierCar_Body", BodyCenter)
            part(CarLED, CarLEDBytes, "LED_Bolide", LEDCenter)
            return model
        end)
        if ok then
            EmbeddedCar.model, EmbeddedCar.objects, EmbeddedCar.state = result, objects, "ready"
        else
            disposeCar(model, objects)
            if not EmbeddedCar.wanted or not ownedGui.Parent or result == "cancelled" then
                EmbeddedCar.state = "new"
            else
                EmbeddedCar.state = "unavailable"
                warn("[NierLibrary] Embedded car skipped: " .. tostring(result))
            end
        end
    end)
end

local BaseConfigFileName = "NIER_Config.json"
local ConfigFileName = BaseConfigFileName
local EnableSave = true

local Flags = {}
local ThemeSettings = {}

local WHITE = Color3.new(1, 1, 1)

local function sessionConfigKey(name)
    local safe = name:gsub("[^%w_]", "_")
    if #safe <= 77 then return "NierSettings_" .. safe end
    local hash = 5381
    for i = 1, #name do hash = (hash * 33 + name:byte(i)) % 4294967296 end
    return "NierSettings_" .. safe:sub(1, 66) .. "_" .. string.format("%08x", hash)
end

local function getFolder(parent, name)
    local folder = parent:FindFirstChild(name)
    if folder and folder:IsA("Folder") then return folder end
    folder = Instance.new("Folder")
    folder.Name, folder.Parent = name, parent
    return folder
end

local mother = getFolder(playerGui, "NIER_Settings")
local universe = tonumber(game.GameId) or 0
local gameKey = tostring(universe > 0 and universe or (game.PlaceId or 0))
local gameFolder
for _, folder in ipairs(mother:GetChildren()) do
    if folder:IsA("Folder") and folder:GetAttribute("GameId") == gameKey then
        gameFolder = folder
        break
    end
end
local function folderName(name)
    if type(name) ~= "string" or name == "" then name = "Game" end
    name = name:gsub("[%c/\\:*?\"<>|]", "_")
    local valid, offset = pcall(utf8.offset, name, 55)
    if valid and offset then name = name:sub(1, offset - 1) end
    return name .. " [" .. gameKey .. "]"
end
if not gameFolder then
    gameFolder = getFolder(mother, folderName(game.Name))
    gameFolder:SetAttribute("GameId", gameKey)
end

-- Disk persistence: <workspace>/NIER_Settings/<Game Name [id]>/<config>.json
local Disk = { cache = {} }
Disk.available = type(writefile) == "function" and type(readfile) == "function"
    and type(isfile) == "function" and type(isfolder) == "function" and type(makefolder) == "function"
function Disk.dir()
    if Disk.path then return Disk.path end
    if not Disk.available then return nil end
    local title
    pcall(function()
        title = game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId).Name
    end)
    if type(title) ~= "string" or title == "" then title = game.Name end
    local root, path = mother.Name, mother.Name .. "/" .. folderName(title)
    local ok = pcall(function()
        if not isfolder(root) then makefolder(root) end
        if not isfolder(path) then makefolder(path) end
    end)
    if not ok then Disk.available = false; return nil end
    Disk.path = path
    return path
end
function Disk.read(name)
    local dir = Disk.dir()
    if not dir then return nil end
    local file = dir .. "/" .. name
    local ok, content = pcall(function()
        if isfile(file) then return readfile(file) end
    end)
    if ok and type(content) == "string" and content ~= "" then return content end
    return nil
end
function Disk.write(name, json)
    local dir = Disk.dir()
    if not dir then return end
    local file = dir .. "/" .. name
    if json == nil then
        Disk.cache[name] = nil
        pcall(function() if isfile(file) and type(delfile) == "function" then delfile(file) end end)
        return
    end
    if Disk.cache[name] == json then return end
    if pcall(writefile, file, json) then Disk.cache[name] = json end
end

local function getSessionConfig(name)
    local f = gameFolder:FindFirstChild(name)
    if f and f:IsA("StringValue") then return f.Value end
    local attr = playerGui:GetAttribute(sessionConfigKey(name))
    if attr ~= nil then return attr end
    local content = Disk.read(name)
    if content then Disk.cache[name] = content end
    return content
end
local function putSessionConfig(name, json)
    pcall(Disk.write, name, json)
    local f = gameFolder:FindFirstChild(name)
    if json == nil then
        if f and f:IsA("StringValue") then f:Destroy() end
    else
        if not f then
            f = Instance.new("StringValue")
            f.Name = name
            f.Value = json
            f.Parent = gameFolder
        else
            f.Value = json
        end
    end
    if playerGui:GetAttribute(sessionConfigKey(name)) ~= nil then
        playerGui:SetAttribute(sessionConfigKey(name), nil)
    end
end

local Cloud = { status = "session", seq = tonumber(gameFolder:GetAttribute("SaveSequence")) or 0 }
function Cloud.statusTo(value)
    Cloud.status = value
    gameFolder:SetAttribute("SaveStatus", value)
    if Cloud.onStatus then Cloud.onStatus() end
end
function Cloud.queue(value, reset)
    if not Cloud.ready or ConfigFileName ~= Cloud.file then return end
    local nextValue = value
    if reset then nextValue = false end
    if Cloud.pending and Cloud.pending.value == nextValue then return end
    if not Cloud.pending and Cloud.saved == nextValue then
        gameFolder:SetAttribute("Unsynced", nil)
        return
    end
    Cloud.seq = Cloud.seq % (2^31 - 1) + 1
    gameFolder:SetAttribute("SaveSequence", Cloud.seq)
    Cloud.pending = { value = nextValue, seq = Cloud.seq, op = reset and "reset" or "save" }
    Cloud.statusTo("saving")
    Cloud.send()
end
function Cloud.send()
    if not Cloud.pending or not Cloud.ready or not Cloud.remote then return end
    local item = Cloud.pending
    Cloud.lastSend = os.clock()
    local ok = pcall(function() Cloud.remote:FireServer(item.op, item.seq, item.value) end)
    if not ok then Cloud.statusTo("failed") end
end
function Cloud.bootstrap(name)
    Cloud.file = name
    local RS = game:GetService("ReplicatedStorage")
    local elapsed = os.clock()
    local remote = RS:FindFirstChild("NierConfigSync_v2")
    while not remote and os.clock() - elapsed < .45 and ownedGui.Parent do
        task.wait(.05)
        remote = RS:FindFirstChild("NierConfigSync_v2")
    end
    if not remote or not remote:IsA("RemoteEvent") then
        Cloud.statusTo("session")
        return
    end
    Cloud.remote, Cloud.waiting = remote, true
    local function updateName()
        local title = remote:GetAttribute("GameName")
        if type(title) == "string" and title ~= "" then gameFolder.Name = folderName(title) end
    end
    updateName()
    Cloud.nameConn = remote:GetAttributeChangedSignal("GameName"):Connect(updateName)
    Cloud.statusTo("loading")
    Cloud.listener = remote.OnClientEvent:Connect(function(event, value, legacy)
        if not ownedGui.Parent then return end
        if event == "loaded" then
            if not Cloud.waiting then
                Cloud.statusTo("rejoin")
                return
            end
            Cloud.ready, Cloud.saved, Cloud.legacy = true, value, legacy
            local localDraft = gameFolder:GetAttribute("Unsynced") == true and getSessionConfig(name)
            if type(localDraft) == "string" and localDraft ~= value then
                Cloud.waiting = false
                Cloud.queue(localDraft)
                return
            end
            if type(value) == "string" then
                local ok = pcall(putSessionConfig, name, value)
                if not ok then Cloud.ready = false; Cloud.statusTo("failed"); Cloud.waiting = false; return end
            elseif value == false then
                putSessionConfig(name, nil)
                putSessionConfig((name:gsub("%.json$", "")) .. ".bak.json", nil)
            end
            gameFolder:SetAttribute("Unsynced", nil)
            Cloud.statusTo(type(value) == "string" and "loaded" or "ready")
            Cloud.waiting = false
        elseif event == "unavailable" then
            Cloud.waiting = false
            Cloud.statusTo("unavailable")
        elseif event == "saved" and Cloud.pending and Cloud.pending.seq == value then
            Cloud.saved, Cloud.pending = Cloud.pending.value, nil
            gameFolder:SetAttribute("Unsynced", nil)
            Cloud.statusTo("saved")
        elseif event == "conflict" then
            Cloud.ready = false
            gameFolder:SetAttribute("Unsynced", nil)
            Cloud.statusTo("conflict")
        elseif event == "failed" and Cloud.pending and Cloud.pending.seq == value then
            Cloud.statusTo("failed")
        end
    end)
    pcall(function() remote:FireServer("load") end)
    local deadline = os.clock() + 5
    while Cloud.waiting and ownedGui.Parent and os.clock() < deadline do task.wait(.05) end
    if Cloud.waiting then Cloud.waiting = false; Cloud.statusTo("unavailable") end
    task.spawn(function()
        while ownedGui.Parent do
            task.wait(5)
            if Cloud.ready and Cloud.pending and os.clock() - (Cloud.lastSend or 0) >= 8 then Cloud.send() end
        end
    end)
end

local LastSavedJson = nil
local LastBackupAt = -1000

local function backupFileName()
    return (ConfigFileName:gsub("%.json$", "")) .. ".bak.json"
end

local stableEncode
stableEncode = function(v)
    local t = type(v)
    if t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "null" end
        return string.format("%.14g", v)
    elseif t == "boolean" then
        return v and "true" or "false"
    elseif t == "string" then
        local ok, s = pcall(function() return HttpService:JSONEncode(v) end)
        return ok and s or "null"
    elseif t == "table" then
        local n = #v
        local isArray = n > 0
        if isArray then
            for k in pairs(v) do
                if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then
                    isArray = false
                    break
                end
            end
        end
        if isArray then
            local out = {}
            for i = 1, n do
                out[i] = stableEncode(v[i]) or "null"
            end
            return "[" .. table.concat(out, ",") .. "]"
        end
        local items = {}
        for k, val in pairs(v) do
            local tv = type(val)
            if tv == "number" or tv == "boolean" or tv == "string" or tv == "table" then
                local enc = stableEncode(val)
                if enc then
                    items[#items + 1] = { tostring(k), enc }
                end
            end
        end
        table.sort(items, function(a, b) return a[1] < b[1] end)
        local out = {}
        for i, it in ipairs(items) do
            local okK, keyJson = pcall(function() return HttpService:JSONEncode(it[1]) end)
            out[i] = (okK and keyJson or '""') .. ":" .. it[2]
        end
        return "{" .. table.concat(out, ",") .. "}"
    end
    return nil
end

local function BuildConfigData(frame)
    local camera = workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
    local pos = frame.AbsolutePosition
    local baseSize = frame.Size
    local absoluteSize = frame.AbsoluteSize

    local data = {
        Width = baseSize.X.Scale == 0 and baseSize.X.Offset or absoluteSize.X,
        Height = baseSize.Y.Scale == 0 and baseSize.Y.Offset or absoluteSize.Y,
    }
    if pos.X < 0 or pos.Y < 0 or pos.X + absoluteSize.X > viewport.X or pos.Y + absoluteSize.Y > viewport.Y then
        data.PosScaleX, data.PosScaleY = 0.5, 0.5
        data.PosX = -(baseSize.X.Offset / 2)
        data.PosY = -(baseSize.Y.Offset / 2)
    else
        data.PosScaleX, data.PosScaleY = frame.Position.X.Scale, frame.Position.Y.Scale
        data.PosX, data.PosY = frame.Position.X.Offset, frame.Position.Y.Offset
    end
    data.Flags = {}
    for name, flag in pairs(Flags) do
        data.Flags[name] = flag.Value
    end
    data.Theme = ThemeSettings
    return data
end

local function SaveConfig(frame, force, syncCarChoice)
    if not EnableSave or not frame then
        return "disabled"
    end
    local okBuild, data = pcall(BuildConfigData, frame)
    if not okBuild then
        return "failed"
    end
    local encoded, json = pcall(stableEncode, data)
    if not encoded or not json then return "failed" end
    local previous = getSessionConfig(ConfigFileName)
    local wrote = force or json ~= LastSavedJson or previous ~= json
    if wrote then
        if previous and previous ~= json and os.clock() - LastBackupAt > 45 then
            if pcall(putSessionConfig, backupFileName(), previous) then LastBackupAt = os.clock() end
        end
        if not pcall(putSessionConfig, ConfigFileName, json) then return "failed" end
        LastSavedJson = json
        if previous ~= json and Cloud.status ~= "conflict" and Cloud.status ~= "rejoin" then
            gameFolder:SetAttribute("Unsynced", true)
        end
    end
    local choice = data.Theme.CarIntroEnabled
    if type(choice) == "boolean" then
        playerGui:SetAttribute(CarPreference.Legacy, nil)
        if syncCarChoice and not Cloud.remote then CarPreference.persist(choice) end
    end
    Cloud.queue(json)
    return wrote and "saved" or "unchanged"
end

local function readConfigFile(name)
    local content = getSessionConfig(name)
    if type(content) ~= "string" or content == "" then return nil end
    local ok2, data = pcall(function()
        return HttpService:JSONDecode(content)
    end)
    if ok2 and type(data) == "table" and type(data.Width) == "number" and type(data.Height) == "number" then
        return data
    end
    return nil
end

local function DeleteConfigFiles()
    putSessionConfig(ConfigFileName, nil)
    putSessionConfig(backupFileName(), nil)
    playerGui:SetAttribute(CarPreference.Legacy, nil)
    LastSavedJson = nil
    Cloud.legacy = nil
    gameFolder:SetAttribute("Unsynced", nil)
    Cloud.queue(nil, true)
end

local function LoadConfig()
    if not EnableSave then
        return
    end
    local data = readConfigFile(ConfigFileName)
    local fromBackup = false
    if not data then
        data = readConfigFile(backupFileName())
        fromBackup = data ~= nil
    end
    if not data then
        return
    end
    if not fromBackup then
        LastSavedJson = stableEncode(data)
    else
        LastSavedJson = nil
    end
    local size = UDim2.fromOffset(data.Width, data.Height)
    local pos
    if data.PosX ~= nil and data.PosY ~= nil then
        pos = UDim2.new(
            tonumber(data.PosScaleX) or 0,
            tonumber(data.PosX) or 0,
            tonumber(data.PosScaleY) or 0,
            tonumber(data.PosY) or 0
        )
    end
    return size, pos, data.Flags, data.Theme, fromBackup
end

local Icons = {
    ["lucide-accessibility"] = "rbxassetid://10709751939",
    ["lucide-activity"] = "rbxassetid://10709752035",
    ["lucide-air-vent"] = "rbxassetid://10709752131",
    ["lucide-airplay"] = "rbxassetid://10709752254",
    ["lucide-alarm-check"] = "rbxassetid://10709752405",
    ["lucide-alarm-clock"] = "rbxassetid://10709752630",
    ["lucide-alarm-clock-off"] = "rbxassetid://10709752508",
    ["lucide-alarm-minus"] = "rbxassetid://10709752732",
    ["lucide-alarm-plus"] = "rbxassetid://10709752825",
    ["lucide-album"] = "rbxassetid://10709752906",
    ["lucide-alert-circle"] = "rbxassetid://10709752996",
    ["lucide-alert-octagon"] = "rbxassetid://10709753064",
    ["lucide-alert-triangle"] = "rbxassetid://10709753149",
    ["lucide-align-center"] = "rbxassetid://10709753570",
    ["lucide-align-center-horizontal"] = "rbxassetid://10709753272",
    ["lucide-align-center-vertical"] = "rbxassetid://10709753421",
    ["lucide-align-end-horizontal"] = "rbxassetid://10709753692",
    ["lucide-align-end-vertical"] = "rbxassetid://10709753808",
    ["lucide-align-horizontal-distribute-center"] = "rbxassetid://10747779791",
    ["lucide-align-horizontal-distribute-end"] = "rbxassetid://10747784534",
    ["lucide-align-horizontal-distribute-start"] = "rbxassetid://10709754118",
    ["lucide-align-horizontal-justify-center"] = "rbxassetid://10709754204",
    ["lucide-align-horizontal-justify-end"] = "rbxassetid://10709754317",
    ["lucide-align-horizontal-justify-start"] = "rbxassetid://10709754436",
    ["lucide-align-horizontal-space-around"] = "rbxassetid://10709754590",
    ["lucide-align-horizontal-space-between"] = "rbxassetid://10709754749",
    ["lucide-align-justify"] = "rbxassetid://10709759610",
    ["lucide-align-left"] = "rbxassetid://10709759764",
    ["lucide-align-right"] = "rbxassetid://10709759895",
    ["lucide-align-start-horizontal"] = "rbxassetid://10709760051",
    ["lucide-align-start-vertical"] = "rbxassetid://10709760244",
    ["lucide-align-vertical-distribute-center"] = "rbxassetid://10709760351",
    ["lucide-align-vertical-distribute-end"] = "rbxassetid://10709760434",
    ["lucide-align-vertical-distribute-start"] = "rbxassetid://10709760612",
    ["lucide-align-vertical-justify-center"] = "rbxassetid://10709760814",
    ["lucide-align-vertical-justify-end"] = "rbxassetid://10709761003",
    ["lucide-align-vertical-justify-start"] = "rbxassetid://10709761176",
    ["lucide-align-vertical-space-around"] = "rbxassetid://10709761324",
    ["lucide-align-vertical-space-between"] = "rbxassetid://10709761434",
    ["lucide-anchor"] = "rbxassetid://10709761530",
    ["lucide-angry"] = "rbxassetid://10709761629",
    ["lucide-annoyed"] = "rbxassetid://10709761722",
    ["lucide-aperture"] = "rbxassetid://10709761813",
    ["lucide-apple"] = "rbxassetid://10709761889",
    ["lucide-archive"] = "rbxassetid://10709762233",
    ["lucide-archive-restore"] = "rbxassetid://10709762058",
    ["lucide-armchair"] = "rbxassetid://10709762327",
    ["lucide-arrow-big-down"] = "rbxassetid://10747796644",
    ["lucide-arrow-big-left"] = "rbxassetid://10709762574",
    ["lucide-arrow-big-right"] = "rbxassetid://10709762727",
    ["lucide-arrow-big-up"] = "rbxassetid://10709762879",
    ["lucide-arrow-down"] = "rbxassetid://10709767827",
    ["lucide-arrow-down-circle"] = "rbxassetid://10709763034",
    ["lucide-arrow-down-left"] = "rbxassetid://10709767656",
    ["lucide-arrow-down-right"] = "rbxassetid://10709767750",
    ["lucide-arrow-left"] = "rbxassetid://10709768114",
    ["lucide-arrow-left-circle"] = "rbxassetid://10709767936",
    ["lucide-arrow-left-right"] = "rbxassetid://10709768019",
    ["lucide-arrow-right"] = "rbxassetid://10709768347",
    ["lucide-arrow-right-circle"] = "rbxassetid://10709768226",
    ["lucide-arrow-up"] = "rbxassetid://10709768939",
    ["lucide-arrow-up-circle"] = "rbxassetid://10709768432",
    ["lucide-arrow-up-down"] = "rbxassetid://10709768538",
    ["lucide-arrow-up-left"] = "rbxassetid://10709768661",
    ["lucide-arrow-up-right"] = "rbxassetid://10709768787",
    ["lucide-asterisk"] = "rbxassetid://10709769095",
    ["lucide-at-sign"] = "rbxassetid://10709769286",
    ["lucide-award"] = "rbxassetid://10709769406",
    ["lucide-axe"] = "rbxassetid://10709769508",
    ["lucide-axis-3d"] = "rbxassetid://10709769598",
    ["lucide-baby"] = "rbxassetid://10709769732",
    ["lucide-backpack"] = "rbxassetid://10709769841",
    ["lucide-baggage-claim"] = "rbxassetid://10709769935",
    ["lucide-banana"] = "rbxassetid://10709770005",
    ["lucide-banknote"] = "rbxassetid://10709770178",
    ["lucide-bar-chart"] = "rbxassetid://10709773755",
    ["lucide-bar-chart-2"] = "rbxassetid://10709770317",
    ["lucide-bar-chart-3"] = "rbxassetid://10709770431",
    ["lucide-bar-chart-4"] = "rbxassetid://10709770560",
    ["lucide-bar-chart-horizontal"] = "rbxassetid://10709773669",
    ["lucide-barcode"] = "rbxassetid://10747360675",
    ["lucide-baseline"] = "rbxassetid://10709773863",
    ["lucide-bath"] = "rbxassetid://10709773963",
    ["lucide-battery"] = "rbxassetid://10709774640",
    ["lucide-battery-charging"] = "rbxassetid://10709774068",
    ["lucide-battery-full"] = "rbxassetid://10709774206",
    ["lucide-battery-low"] = "rbxassetid://10709774370",
    ["lucide-battery-medium"] = "rbxassetid://10709774513",
    ["lucide-beaker"] = "rbxassetid://10709774756",
    ["lucide-bed"] = "rbxassetid://10709775036",
    ["lucide-bed-double"] = "rbxassetid://10709774864",
    ["lucide-bed-single"] = "rbxassetid://10709774968",
    ["lucide-beer"] = "rbxassetid://10709775167",
    ["lucide-bell"] = "rbxassetid://10709775704",
    ["lucide-bell-minus"] = "rbxassetid://10709775241",
    ["lucide-bell-off"] = "rbxassetid://10709775320",
    ["lucide-bell-plus"] = "rbxassetid://10709775448",
    ["lucide-bell-ring"] = "rbxassetid://10709775560",
    ["lucide-bike"] = "rbxassetid://10709775894",
    ["lucide-binary"] = "rbxassetid://10709776050",
    ["lucide-bitcoin"] = "rbxassetid://10709776126",
    ["lucide-bluetooth"] = "rbxassetid://10709776655",
    ["lucide-bluetooth-connected"] = "rbxassetid://10709776240",
    ["lucide-bluetooth-off"] = "rbxassetid://10709776344",
    ["lucide-bluetooth-searching"] = "rbxassetid://10709776501",
    ["lucide-bold"] = "rbxassetid://10747813908",
    ["lucide-bomb"] = "rbxassetid://10709781460",
    ["lucide-bone"] = "rbxassetid://10709781605",
    ["lucide-book"] = "rbxassetid://10709781824",
    ["lucide-book-open"] = "rbxassetid://10709781717",
    ["lucide-bookmark"] = "rbxassetid://10709782154",
    ["lucide-bookmark-minus"] = "rbxassetid://10709781919",
    ["lucide-bookmark-plus"] = "rbxassetid://10709782044",
    ["lucide-bot"] = "rbxassetid://10709782230",
    ["lucide-box"] = "rbxassetid://10709782497",
    ["lucide-box-select"] = "rbxassetid://10709782342",
    ["lucide-boxes"] = "rbxassetid://10709782582",
    ["lucide-briefcase"] = "rbxassetid://10709782662",
    ["lucide-brush"] = "rbxassetid://10709782758",
    ["lucide-bug"] = "rbxassetid://10709782845",
    ["lucide-building"] = "rbxassetid://10709783051",
    ["lucide-building-2"] = "rbxassetid://10709782939",
    ["lucide-bus"] = "rbxassetid://10709783137",
    ["lucide-cake"] = "rbxassetid://10709783217",
    ["lucide-calculator"] = "rbxassetid://10709783311",
    ["lucide-calendar"] = "rbxassetid://10709789505",
    ["lucide-calendar-check"] = "rbxassetid://10709783474",
    ["lucide-calendar-check-2"] = "rbxassetid://10709783392",
    ["lucide-calendar-clock"] = "rbxassetid://10709783577",
    ["lucide-calendar-days"] = "rbxassetid://10709783673",
    ["lucide-calendar-heart"] = "rbxassetid://10709783835",
    ["lucide-calendar-minus"] = "rbxassetid://10709783959",
    ["lucide-calendar-off"] = "rbxassetid://10709788784",
    ["lucide-calendar-plus"] = "rbxassetid://10709788937",
    ["lucide-calendar-range"] = "rbxassetid://10709789053",
    ["lucide-calendar-search"] = "rbxassetid://10709789200",
    ["lucide-calendar-x"] = "rbxassetid://10709789407",
    ["lucide-calendar-x-2"] = "rbxassetid://10709789329",
    ["lucide-camera"] = "rbxassetid://10709789686",
    ["lucide-camera-off"] = "rbxassetid://10747822677",
    ["lucide-car"] = "rbxassetid://10709789810",
    ["lucide-carrot"] = "rbxassetid://10709789960",
    ["lucide-cast"] = "rbxassetid://10709790097",
    ["lucide-charge"] = "rbxassetid://10709790202",
    ["lucide-check"] = "rbxassetid://10709790644",
    ["lucide-check-circle"] = "rbxassetid://10709790387",
    ["lucide-check-circle-2"] = "rbxassetid://10709790298",
    ["lucide-check-square"] = "rbxassetid://10709790537",
    ["lucide-chef-hat"] = "rbxassetid://10709790757",
    ["lucide-cherry"] = "rbxassetid://10709790875",
    ["lucide-chevron-down"] = "rbxassetid://10709790948",
    ["lucide-chevron-first"] = "rbxassetid://10709791015",
    ["lucide-chevron-last"] = "rbxassetid://10709791130",
    ["lucide-chevron-left"] = "rbxassetid://10709791281",
    ["lucide-chevron-right"] = "rbxassetid://10709791437",
    ["lucide-chevron-up"] = "rbxassetid://10709791523",
    ["lucide-chevrons-down"] = "rbxassetid://10709796864",
    ["lucide-chevrons-down-up"] = "rbxassetid://10709791632",
    ["lucide-chevrons-left"] = "rbxassetid://10709797151",
    ["lucide-chevrons-left-right"] = "rbxassetid://10709797006",
    ["lucide-chevrons-right"] = "rbxassetid://10709797382",
    ["lucide-chevrons-right-left"] = "rbxassetid://10709797274",
    ["lucide-chevrons-up"] = "rbxassetid://10709797622",
    ["lucide-chevrons-up-down"] = "rbxassetid://10709797508",
    ["lucide-chrome"] = "rbxassetid://10709797725",
    ["lucide-circle"] = "rbxassetid://10709798174",
    ["lucide-circle-dot"] = "rbxassetid://10709797837",
    ["lucide-circle-ellipsis"] = "rbxassetid://10709797985",
    ["lucide-circle-slashed"] = "rbxassetid://10709798100",
    ["lucide-citrus"] = "rbxassetid://10709798276",
    ["lucide-clapperboard"] = "rbxassetid://10709798350",
    ["lucide-clipboard"] = "rbxassetid://10709799288",
    ["lucide-clipboard-check"] = "rbxassetid://10709798443",
    ["lucide-clipboard-copy"] = "rbxassetid://10709798574",
    ["lucide-clipboard-edit"] = "rbxassetid://10709798682",
    ["lucide-clipboard-list"] = "rbxassetid://10709798792",
    ["lucide-clipboard-signature"] = "rbxassetid://10709798890",
    ["lucide-clipboard-type"] = "rbxassetid://10709798999",
    ["lucide-clipboard-x"] = "rbxassetid://10709799124",
    ["lucide-clock"] = "rbxassetid://10709805144",
    ["lucide-clock-1"] = "rbxassetid://10709799535",
    ["lucide-clock-10"] = "rbxassetid://10709799718",
    ["lucide-clock-11"] = "rbxassetid://10709799818",
    ["lucide-clock-12"] = "rbxassetid://10709799962",
    ["lucide-clock-2"] = "rbxassetid://10709803876",
    ["lucide-clock-3"] = "rbxassetid://10709803989",
    ["lucide-clock-4"] = "rbxassetid://10709804164",
    ["lucide-clock-5"] = "rbxassetid://10709804291",
    ["lucide-clock-6"] = "rbxassetid://10709804435",
    ["lucide-clock-7"] = "rbxassetid://10709804599",
    ["lucide-clock-8"] = "rbxassetid://10709804784",
    ["lucide-clock-9"] = "rbxassetid://10709804996",
    ["lucide-cloud"] = "rbxassetid://10709806740",
    ["lucide-cloud-cog"] = "rbxassetid://10709805262",
    ["lucide-cloud-drizzle"] = "rbxassetid://10709805371",
    ["lucide-cloud-fog"] = "rbxassetid://10709805477",
    ["lucide-cloud-hail"] = "rbxassetid://10709805596",
    ["lucide-cloud-lightning"] = "rbxassetid://10709805727",
    ["lucide-cloud-moon"] = "rbxassetid://10709805942",
    ["lucide-cloud-moon-rain"] = "rbxassetid://10709805838",
    ["lucide-cloud-off"] = "rbxassetid://10709806060",
    ["lucide-cloud-rain"] = "rbxassetid://10709806277",
    ["lucide-cloud-rain-wind"] = "rbxassetid://10709806166",
    ["lucide-cloud-snow"] = "rbxassetid://10709806374",
    ["lucide-cloud-sun"] = "rbxassetid://10709806631",
    ["lucide-cloud-sun-rain"] = "rbxassetid://10709806475",
    ["lucide-cloudy"] = "rbxassetid://10709806859",
    ["lucide-clover"] = "rbxassetid://10709806995",
    ["lucide-code"] = "rbxassetid://10709810463",
    ["lucide-code-2"] = "rbxassetid://10709807111",
    ["lucide-codepen"] = "rbxassetid://10709810534",
    ["lucide-codesandbox"] = "rbxassetid://10709810676",
    ["lucide-coffee"] = "rbxassetid://10709810814",
    ["lucide-cog"] = "rbxassetid://10709810948",
    ["lucide-coins"] = "rbxassetid://10709811110",
    ["lucide-columns"] = "rbxassetid://10709811261",
    ["lucide-command"] = "rbxassetid://10709811365",
    ["lucide-compass"] = "rbxassetid://10709811445",
    ["lucide-component"] = "rbxassetid://10709811595",
    ["lucide-concierge-bell"] = "rbxassetid://10709811706",
    ["lucide-connection"] = "rbxassetid://10747361219",
    ["lucide-contact"] = "rbxassetid://10709811834",
    ["lucide-contrast"] = "rbxassetid://10709811939",
    ["lucide-cookie"] = "rbxassetid://10709812067",
    ["lucide-copy"] = "rbxassetid://10709812159",
    ["lucide-copyleft"] = "rbxassetid://10709812251",
    ["lucide-copyright"] = "rbxassetid://10709812311",
    ["lucide-corner-down-left"] = "rbxassetid://10709812396",
    ["lucide-corner-down-right"] = "rbxassetid://10709812485",
    ["lucide-corner-left-down"] = "rbxassetid://10709812632",
    ["lucide-corner-left-up"] = "rbxassetid://10709812784",
    ["lucide-corner-right-down"] = "rbxassetid://10709812939",
    ["lucide-corner-right-up"] = "rbxassetid://10709813094",
    ["lucide-corner-up-left"] = "rbxassetid://10709813185",
    ["lucide-corner-up-right"] = "rbxassetid://10709813281",
    ["lucide-cpu"] = "rbxassetid://10709813383",
    ["lucide-croissant"] = "rbxassetid://10709818125",
    ["lucide-crop"] = "rbxassetid://10709818245",
    ["lucide-cross"] = "rbxassetid://10709818399",
    ["lucide-crosshair"] = "rbxassetid://10709818534",
    ["lucide-crown"] = "rbxassetid://10709818626",
    ["lucide-cup-soda"] = "rbxassetid://10709818763",
    ["lucide-curly-braces"] = "rbxassetid://10709818847",
    ["lucide-currency"] = "rbxassetid://10709818931",
    ["lucide-database"] = "rbxassetid://10709818996",
    ["lucide-delete"] = "rbxassetid://10709819059",
    ["lucide-diamond"] = "rbxassetid://10709819149",
    ["lucide-dice-1"] = "rbxassetid://10709819266",
    ["lucide-dice-2"] = "rbxassetid://10709819361",
    ["lucide-dice-3"] = "rbxassetid://10709819508",
    ["lucide-dice-4"] = "rbxassetid://10709819670",
    ["lucide-dice-5"] = "rbxassetid://10709819801",
    ["lucide-dice-6"] = "rbxassetid://10709819896",
    ["lucide-dices"] = "rbxassetid://10723343321",
    ["lucide-diff"] = "rbxassetid://10723343416",
    ["lucide-disc"] = "rbxassetid://10723343537",
    ["lucide-divide"] = "rbxassetid://10723343805",
    ["lucide-divide-circle"] = "rbxassetid://10723343636",
    ["lucide-divide-square"] = "rbxassetid://10723343737",
    ["lucide-dollar-sign"] = "rbxassetid://10723343958",
    ["lucide-download"] = "rbxassetid://10723344270",
    ["lucide-download-cloud"] = "rbxassetid://10723344088",
    ["lucide-droplet"] = "rbxassetid://10723344432",
    ["lucide-droplets"] = "rbxassetid://10734883356",
    ["lucide-drumstick"] = "rbxassetid://10723344737",
    ["lucide-edit"] = "rbxassetid://10734883598",
    ["lucide-edit-2"] = "rbxassetid://10723344885",
    ["lucide-edit-3"] = "rbxassetid://10723345088",
    ["lucide-egg"] = "rbxassetid://10723345518",
    ["lucide-egg-fried"] = "rbxassetid://10723345347",
    ["lucide-electricity"] = "rbxassetid://10723345749",
    ["lucide-electricity-off"] = "rbxassetid://10723345643",
    ["lucide-equal"] = "rbxassetid://10723345990",
    ["lucide-equal-not"] = "rbxassetid://10723345866",
    ["lucide-eraser"] = "rbxassetid://10723346158",
    ["lucide-euro"] = "rbxassetid://10723346372",
    ["lucide-expand"] = "rbxassetid://10723346553",
    ["lucide-external-link"] = "rbxassetid://10723346684",
    ["lucide-eye"] = "rbxassetid://10723346959",
    ["lucide-eye-off"] = "rbxassetid://10723346871",
    ["lucide-factory"] = "rbxassetid://10723347051",
    ["lucide-fan"] = "rbxassetid://10723354359",
    ["lucide-fast-forward"] = "rbxassetid://10723354521",
    ["lucide-feather"] = "rbxassetid://10723354671",
    ["lucide-figma"] = "rbxassetid://10723354801",
    ["lucide-file"] = "rbxassetid://10723374641",
    ["lucide-file-archive"] = "rbxassetid://10723354921",
    ["lucide-file-audio"] = "rbxassetid://10723355148",
    ["lucide-file-audio-2"] = "rbxassetid://10723355026",
    ["lucide-file-axis-3d"] = "rbxassetid://10723355272",
    ["lucide-file-badge"] = "rbxassetid://10723355622",
    ["lucide-file-badge-2"] = "rbxassetid://10723355451",
    ["lucide-file-bar-chart"] = "rbxassetid://10723355887",
    ["lucide-file-bar-chart-2"] = "rbxassetid://10723355746",
    ["lucide-file-box"] = "rbxassetid://10723355989",
    ["lucide-file-check"] = "rbxassetid://10723356210",
    ["lucide-file-check-2"] = "rbxassetid://10723356100",
    ["lucide-file-clock"] = "rbxassetid://10723356329",
    ["lucide-file-code"] = "rbxassetid://10723356507",
    ["lucide-file-cog"] = "rbxassetid://10723356830",
    ["lucide-file-cog-2"] = "rbxassetid://10723356676",
    ["lucide-file-diff"] = "rbxassetid://10723357039",
    ["lucide-file-digit"] = "rbxassetid://10723357151",
    ["lucide-file-down"] = "rbxassetid://10723357322",
    ["lucide-file-edit"] = "rbxassetid://10723357495",
    ["lucide-file-heart"] = "rbxassetid://10723357637",
    ["lucide-file-image"] = "rbxassetid://10723357790",
    ["lucide-file-input"] = "rbxassetid://10723357933",
    ["lucide-file-json"] = "rbxassetid://10723364435",
    ["lucide-file-json-2"] = "rbxassetid://10723364361",
    ["lucide-file-key"] = "rbxassetid://10723364605",
    ["lucide-file-key-2"] = "rbxassetid://10723364515",
    ["lucide-file-line-chart"] = "rbxassetid://10723364725",
    ["lucide-file-lock"] = "rbxassetid://10723364957",
    ["lucide-file-lock-2"] = "rbxassetid://10723364861",
    ["lucide-file-minus"] = "rbxassetid://10723365254",
    ["lucide-file-minus-2"] = "rbxassetid://10723365086",
    ["lucide-file-output"] = "rbxassetid://10723365457",
    ["lucide-file-pie-chart"] = "rbxassetid://10723365598",
    ["lucide-file-plus"] = "rbxassetid://10723365877",
    ["lucide-file-plus-2"] = "rbxassetid://10723365766",
    ["lucide-file-question"] = "rbxassetid://10723365987",
    ["lucide-file-scan"] = "rbxassetid://10723366167",
    ["lucide-file-search"] = "rbxassetid://10723366550",
    ["lucide-file-search-2"] = "rbxassetid://10723366340",
    ["lucide-file-signature"] = "rbxassetid://10723366741",
    ["lucide-file-spreadsheet"] = "rbxassetid://10723366962",
    ["lucide-file-symlink"] = "rbxassetid://10723367098",
    ["lucide-file-terminal"] = "rbxassetid://10723367244",
    ["lucide-file-text"] = "rbxassetid://10723367380",
    ["lucide-file-type"] = "rbxassetid://10723367606",
    ["lucide-file-type-2"] = "rbxassetid://10723367509",
    ["lucide-file-up"] = "rbxassetid://10723367734",
    ["lucide-file-video"] = "rbxassetid://10723373884",
    ["lucide-file-video-2"] = "rbxassetid://10723367834",
    ["lucide-file-volume"] = "rbxassetid://10723374172",
    ["lucide-file-volume-2"] = "rbxassetid://10723374030",
    ["lucide-file-warning"] = "rbxassetid://10723374276",
    ["lucide-file-x"] = "rbxassetid://10723374544",
    ["lucide-file-x-2"] = "rbxassetid://10723374378",
    ["lucide-files"] = "rbxassetid://10723374759",
    ["lucide-film"] = "rbxassetid://10723374981",
    ["lucide-filter"] = "rbxassetid://10723375128",
    ["lucide-fingerprint"] = "rbxassetid://10723375250",
    ["lucide-flag"] = "rbxassetid://10723375890",
    ["lucide-flag-off"] = "rbxassetid://10723375443",
    ["lucide-flag-triangle-left"] = "rbxassetid://10723375608",
    ["lucide-flag-triangle-right"] = "rbxassetid://10723375727",
    ["lucide-flame"] = "rbxassetid://10723376114",
    ["lucide-flashlight"] = "rbxassetid://10723376471",
    ["lucide-flashlight-off"] = "rbxassetid://10723376365",
    ["lucide-flask-conical"] = "rbxassetid://10734883986",
    ["lucide-flask-round"] = "rbxassetid://10723376614",
    ["lucide-flip-horizontal"] = "rbxassetid://10723376884",
    ["lucide-flip-horizontal-2"] = "rbxassetid://10723376745",
    ["lucide-flip-vertical"] = "rbxassetid://10723377138",
    ["lucide-flip-vertical-2"] = "rbxassetid://10723377026",
    ["lucide-flower"] = "rbxassetid://10747830374",
    ["lucide-flower-2"] = "rbxassetid://10723377305",
    ["lucide-focus"] = "rbxassetid://10723377537",
    ["lucide-folder"] = "rbxassetid://10723387563",
    ["lucide-folder-archive"] = "rbxassetid://10723384478",
    ["lucide-folder-check"] = "rbxassetid://10723384605",
    ["lucide-folder-clock"] = "rbxassetid://10723384731",
    ["lucide-folder-closed"] = "rbxassetid://10723384893",
    ["lucide-folder-cog"] = "rbxassetid://10723385213",
    ["lucide-folder-cog-2"] = "rbxassetid://10723385036",
    ["lucide-folder-down"] = "rbxassetid://10723385338",
    ["lucide-folder-edit"] = "rbxassetid://10723385445",
    ["lucide-folder-heart"] = "rbxassetid://10723385545",
    ["lucide-folder-input"] = "rbxassetid://10723385721",
    ["lucide-folder-key"] = "rbxassetid://10723385848",
    ["lucide-folder-lock"] = "rbxassetid://10723386005",
    ["lucide-folder-minus"] = "rbxassetid://10723386127",
    ["lucide-folder-open"] = "rbxassetid://10723386277",
    ["lucide-folder-output"] = "rbxassetid://10723386386",
    ["lucide-folder-plus"] = "rbxassetid://10723386531",
    ["lucide-folder-search"] = "rbxassetid://10723386787",
    ["lucide-folder-search-2"] = "rbxassetid://10723386674",
    ["lucide-folder-symlink"] = "rbxassetid://10723386930",
    ["lucide-folder-tree"] = "rbxassetid://10723387085",
    ["lucide-folder-up"] = "rbxassetid://10723387265",
    ["lucide-folder-x"] = "rbxassetid://10723387448",
    ["lucide-folders"] = "rbxassetid://10723387721",
    ["lucide-form-input"] = "rbxassetid://10723387841",
    ["lucide-forward"] = "rbxassetid://10723388016",
    ["lucide-frame"] = "rbxassetid://10723394389",
    ["lucide-framer"] = "rbxassetid://10723394565",
    ["lucide-frown"] = "rbxassetid://10723394681",
    ["lucide-fuel"] = "rbxassetid://10723394846",
    ["lucide-function-square"] = "rbxassetid://10723395041",
    ["lucide-gamepad"] = "rbxassetid://10723395457",
    ["lucide-gamepad-2"] = "rbxassetid://10723395215",
    ["lucide-gauge"] = "rbxassetid://10723395708",
    ["lucide-gavel"] = "rbxassetid://10723395896",
    ["lucide-gem"] = "rbxassetid://10723396000",
    ["lucide-ghost"] = "rbxassetid://10723396107",
    ["lucide-gift"] = "rbxassetid://10723396402",
    ["lucide-gift-card"] = "rbxassetid://10723396225",
    ["lucide-git-branch"] = "rbxassetid://10723396676",
    ["lucide-git-branch-plus"] = "rbxassetid://10723396542",
    ["lucide-git-commit"] = "rbxassetid://10723396812",
    ["lucide-git-compare"] = "rbxassetid://10723396954",
    ["lucide-git-fork"] = "rbxassetid://10723397049",
    ["lucide-git-merge"] = "rbxassetid://10723397165",
    ["lucide-git-pull-request"] = "rbxassetid://10723397431",
    ["lucide-git-pull-request-closed"] = "rbxassetid://10723397268",
    ["lucide-git-pull-request-draft"] = "rbxassetid://10734884302",
    ["lucide-glass"] = "rbxassetid://10723397788",
    ["lucide-glass-2"] = "rbxassetid://10723397529",
    ["lucide-glass-water"] = "rbxassetid://10723397678",
    ["lucide-glasses"] = "rbxassetid://10723397895",
    ["lucide-globe"] = "rbxassetid://10723404337",
    ["lucide-globe-2"] = "rbxassetid://10723398002",
    ["lucide-grab"] = "rbxassetid://10723404472",
    ["lucide-graduation-cap"] = "rbxassetid://10723404691",
    ["lucide-grape"] = "rbxassetid://10723404822",
    ["lucide-grid"] = "rbxassetid://10723404936",
    ["lucide-grip-horizontal"] = "rbxassetid://10723405089",
    ["lucide-grip-vertical"] = "rbxassetid://10723405236",
    ["lucide-hammer"] = "rbxassetid://10723405360",
    ["lucide-hand"] = "rbxassetid://10723405649",
    ["lucide-hand-metal"] = "rbxassetid://10723405508",
    ["lucide-hard-drive"] = "rbxassetid://10723405749",
    ["lucide-hard-hat"] = "rbxassetid://10723405859",
    ["lucide-hash"] = "rbxassetid://10723405975",
    ["lucide-haze"] = "rbxassetid://10723406078",
    ["lucide-headphones"] = "rbxassetid://10723406165",
    ["lucide-heart"] = "rbxassetid://10723406885",
    ["lucide-heart-crack"] = "rbxassetid://10723406299",
    ["lucide-heart-handshake"] = "rbxassetid://10723406480",
    ["lucide-heart-off"] = "rbxassetid://10723406662",
    ["lucide-heart-pulse"] = "rbxassetid://10723406795",
    ["lucide-help-circle"] = "rbxassetid://10723406988",
    ["lucide-hexagon"] = "rbxassetid://10723407092",
    ["lucide-highlighter"] = "rbxassetid://10723407192",
    ["lucide-history"] = "rbxassetid://10723407335",
    ["lucide-home"] = "rbxassetid://10723407389",
    ["lucide-hourglass"] = "rbxassetid://10723407498",
    ["lucide-ice-cream"] = "rbxassetid://10723414308",
    ["lucide-image"] = "rbxassetid://10723415040",
    ["lucide-image-minus"] = "rbxassetid://10723414487",
    ["lucide-image-off"] = "rbxassetid://10723414677",
    ["lucide-image-plus"] = "rbxassetid://10723414827",
    ["lucide-import"] = "rbxassetid://10723415205",
    ["lucide-inbox"] = "rbxassetid://10723415335",
    ["lucide-indent"] = "rbxassetid://10723415494",
    ["lucide-indian-rupee"] = "rbxassetid://10723415642",
    ["lucide-infinity"] = "rbxassetid://10723415766",
    ["lucide-info"] = "rbxassetid://10723415903",
    ["lucide-inspect"] = "rbxassetid://10723416057",
    ["lucide-italic"] = "rbxassetid://10723416195",
    ["lucide-japanese-yen"] = "rbxassetid://10723416363",
    ["lucide-joystick"] = "rbxassetid://10723416527",
    ["lucide-key"] = "rbxassetid://10723416652",
    ["lucide-keyboard"] = "rbxassetid://10723416765",
    ["lucide-lamp"] = "rbxassetid://10723417513",
    ["lucide-lamp-ceiling"] = "rbxassetid://10723416922",
    ["lucide-lamp-desk"] = "rbxassetid://10723417016",
    ["lucide-lamp-floor"] = "rbxassetid://10723417131",
    ["lucide-lamp-wall-down"] = "rbxassetid://10723417240",
    ["lucide-lamp-wall-up"] = "rbxassetid://10723417356",
    ["lucide-landmark"] = "rbxassetid://10723417608",
    ["lucide-languages"] = "rbxassetid://10723417703",
    ["lucide-laptop"] = "rbxassetid://10723423881",
    ["lucide-laptop-2"] = "rbxassetid://10723417797",
    ["lucide-lasso"] = "rbxassetid://10723424235",
    ["lucide-lasso-select"] = "rbxassetid://10723424058",
    ["lucide-laugh"] = "rbxassetid://10723424372",
    ["lucide-layers"] = "rbxassetid://10723424505",
    ["lucide-layout"] = "rbxassetid://10723425376",
    ["lucide-layout-dashboard"] = "rbxassetid://10723424646",
    ["lucide-layout-grid"] = "rbxassetid://10723424838",
    ["lucide-layout-list"] = "rbxassetid://10723424963",
    ["lucide-layout-template"] = "rbxassetid://10723425187",
    ["lucide-leaf"] = "rbxassetid://10723425539",
    ["lucide-library"] = "rbxassetid://10723425615",
    ["lucide-life-buoy"] = "rbxassetid://10723425685",
    ["lucide-lightbulb"] = "rbxassetid://10723425852",
    ["lucide-lightbulb-off"] = "rbxassetid://10723425762",
    ["lucide-line-chart"] = "rbxassetid://10723426393",
    ["lucide-link"] = "rbxassetid://10723426722",
    ["lucide-link-2"] = "rbxassetid://10723426595",
    ["lucide-link-2-off"] = "rbxassetid://10723426513",
    ["lucide-list"] = "rbxassetid://10723433811",
    ["lucide-list-checks"] = "rbxassetid://10734884548",
    ["lucide-list-end"] = "rbxassetid://10723426886",
    ["lucide-list-minus"] = "rbxassetid://10723426986",
    ["lucide-list-music"] = "rbxassetid://10723427081",
    ["lucide-list-ordered"] = "rbxassetid://10723427199",
    ["lucide-list-plus"] = "rbxassetid://10723427334",
    ["lucide-list-start"] = "rbxassetid://10723427494",
    ["lucide-list-video"] = "rbxassetid://10723427619",
    ["lucide-list-x"] = "rbxassetid://10723433655",
    ["lucide-loader"] = "rbxassetid://10723434070",
    ["lucide-loader-2"] = "rbxassetid://10723433935",
    ["lucide-locate"] = "rbxassetid://10723434557",
    ["lucide-locate-fixed"] = "rbxassetid://10723434236",
    ["lucide-locate-off"] = "rbxassetid://10723434379",
    ["lucide-lock"] = "rbxassetid://10723434711",
    ["lucide-log-in"] = "rbxassetid://10723434830",
    ["lucide-log-out"] = "rbxassetid://10723434906",
    ["lucide-luggage"] = "rbxassetid://10723434993",
    ["lucide-magnet"] = "rbxassetid://10723435069",
    ["lucide-mail"] = "rbxassetid://10734885430",
    ["lucide-mail-check"] = "rbxassetid://10723435182",
    ["lucide-mail-minus"] = "rbxassetid://10723435261",
    ["lucide-mail-open"] = "rbxassetid://10723435342",
    ["lucide-mail-plus"] = "rbxassetid://10723435443",
    ["lucide-mail-question"] = "rbxassetid://10723435515",
    ["lucide-mail-search"] = "rbxassetid://10734884739",
    ["lucide-mail-warning"] = "rbxassetid://10734885015",
    ["lucide-mail-x"] = "rbxassetid://10734885247",
    ["lucide-mails"] = "rbxassetid://10734885614",
    ["lucide-map"] = "rbxassetid://10734886202",
    ["lucide-map-pin"] = "rbxassetid://10734886004",
    ["lucide-map-pin-off"] = "rbxassetid://10734885803",
    ["lucide-maximize"] = "rbxassetid://10734886735",
    ["lucide-maximize-2"] = "rbxassetid://10734886496",
    ["lucide-medal"] = "rbxassetid://10734887072",
    ["lucide-megaphone"] = "rbxassetid://10734887454",
    ["lucide-megaphone-off"] = "rbxassetid://10734887311",
    ["lucide-meh"] = "rbxassetid://10734887603",
    ["lucide-menu"] = "rbxassetid://10734887784",
    ["lucide-message-circle"] = "rbxassetid://10734888000",
    ["lucide-message-square"] = "rbxassetid://10734888228",
    ["lucide-mic"] = "rbxassetid://10734888864",
    ["lucide-mic-2"] = "rbxassetid://10734888430",
    ["lucide-mic-off"] = "rbxassetid://10734888646",
    ["lucide-microscope"] = "rbxassetid://10734889106",
    ["lucide-microwave"] = "rbxassetid://10734895076",
    ["lucide-milestone"] = "rbxassetid://10734895310",
    ["lucide-minimize"] = "rbxassetid://10734895698",
    ["lucide-minimize-2"] = "rbxassetid://10734895530",
    ["lucide-minus"] = "rbxassetid://10734896206",
    ["lucide-minus-circle"] = "rbxassetid://10734895856",
    ["lucide-minus-square"] = "rbxassetid://10734896029",
    ["lucide-monitor"] = "rbxassetid://10734896881",
    ["lucide-monitor-off"] = "rbxassetid://10734896360",
    ["lucide-monitor-speaker"] = "rbxassetid://10734896512",
    ["lucide-moon"] = "rbxassetid://10734897102",
    ["lucide-more-horizontal"] = "rbxassetid://10734897250",
    ["lucide-more-vertical"] = "rbxassetid://10734897387",
    ["lucide-mountain"] = "rbxassetid://10734897956",
    ["lucide-mountain-snow"] = "rbxassetid://10734897665",
    ["lucide-mouse"] = "rbxassetid://10734898592",
    ["lucide-mouse-pointer"] = "rbxassetid://10734898476",
    ["lucide-mouse-pointer-2"] = "rbxassetid://10734898194",
    ["lucide-mouse-pointer-click"] = "rbxassetid://10734898355",
    ["lucide-move"] = "rbxassetid://10734900011",
    ["lucide-move-3d"] = "rbxassetid://10734898756",
    ["lucide-move-diagonal"] = "rbxassetid://10734899164",
    ["lucide-move-diagonal-2"] = "rbxassetid://10734898934",
    ["lucide-move-horizontal"] = "rbxassetid://10734899414",
    ["lucide-move-vertical"] = "rbxassetid://10734899821",
    ["lucide-music"] = "rbxassetid://10734905958",
    ["lucide-music-2"] = "rbxassetid://10734900215",
    ["lucide-music-3"] = "rbxassetid://10734905665",
    ["lucide-music-4"] = "rbxassetid://10734905823",
    ["lucide-navigation"] = "rbxassetid://10734906744",
    ["lucide-navigation-2"] = "rbxassetid://10734906332",
    ["lucide-navigation-2-off"] = "rbxassetid://10734906144",
    ["lucide-navigation-off"] = "rbxassetid://10734906580",
    ["lucide-network"] = "rbxassetid://10734906975",
    ["lucide-newspaper"] = "rbxassetid://10734907168",
    ["lucide-octagon"] = "rbxassetid://10734907361",
    ["lucide-option"] = "rbxassetid://10734907649",
    ["lucide-outdent"] = "rbxassetid://10734907933",
    ["lucide-package"] = "rbxassetid://10734909540",
    ["lucide-package-2"] = "rbxassetid://10734908151",
    ["lucide-package-check"] = "rbxassetid://10734908384",
    ["lucide-package-minus"] = "rbxassetid://10734908626",
    ["lucide-package-open"] = "rbxassetid://10734908793",
    ["lucide-package-plus"] = "rbxassetid://10734909016",
    ["lucide-package-search"] = "rbxassetid://10734909196",
    ["lucide-package-x"] = "rbxassetid://10734909375",
    ["lucide-paint-bucket"] = "rbxassetid://10734909847",
    ["lucide-paintbrush"] = "rbxassetid://10734910187",
    ["lucide-paintbrush-2"] = "rbxassetid://10734910030",
    ["lucide-palette"] = "rbxassetid://10734910430",
    ["lucide-palmtree"] = "rbxassetid://10734910680",
    ["lucide-paperclip"] = "rbxassetid://10734910927",
    ["lucide-party-popper"] = "rbxassetid://10734918735",
    ["lucide-pause"] = "rbxassetid://10734919336",
    ["lucide-pause-circle"] = "rbxassetid://10735024209",
    ["lucide-pause-octagon"] = "rbxassetid://10734919143",
    ["lucide-pen-tool"] = "rbxassetid://10734919503",
    ["lucide-pencil"] = "rbxassetid://10734919691",
    ["lucide-percent"] = "rbxassetid://10734919919",
    ["lucide-person-standing"] = "rbxassetid://10734920149",
    ["lucide-phone"] = "rbxassetid://10734921524",
    ["lucide-phone-call"] = "rbxassetid://10734920305",
    ["lucide-phone-forwarded"] = "rbxassetid://10734920508",
    ["lucide-phone-incoming"] = "rbxassetid://10734920694",
    ["lucide-phone-missed"] = "rbxassetid://10734920845",
    ["lucide-phone-off"] = "rbxassetid://10734921077",
    ["lucide-phone-outgoing"] = "rbxassetid://10734921288",
    ["lucide-pie-chart"] = "rbxassetid://10734921727",
    ["lucide-piggy-bank"] = "rbxassetid://10734921935",
    ["lucide-pin"] = "rbxassetid://10734922324",
    ["lucide-pin-off"] = "rbxassetid://10734922180",
    ["lucide-pipette"] = "rbxassetid://10734922497",
    ["lucide-pizza"] = "rbxassetid://10734922774",
    ["lucide-plane"] = "rbxassetid://10734922971",
    ["lucide-play"] = "rbxassetid://10734923549",
    ["lucide-play-circle"] = "rbxassetid://10734923214",
    ["lucide-plus"] = "rbxassetid://10734924532",
    ["lucide-plus-circle"] = "rbxassetid://10734923868",
    ["lucide-plus-square"] = "rbxassetid://10734924219",
    ["lucide-podcast"] = "rbxassetid://10734929553",
    ["lucide-pointer"] = "rbxassetid://10734929723",
    ["lucide-pound-sterling"] = "rbxassetid://10734929981",
    ["lucide-power"] = "rbxassetid://10734930466",
    ["lucide-power-off"] = "rbxassetid://10734930257",
    ["lucide-printer"] = "rbxassetid://10734930632",
    ["lucide-puzzle"] = "rbxassetid://10734930886",
    ["lucide-quote"] = "rbxassetid://10734931234",
    ["lucide-radio"] = "rbxassetid://10734931596",
    ["lucide-radio-receiver"] = "rbxassetid://10734931402",
    ["lucide-rectangle-horizontal"] = "rbxassetid://10734931777",
    ["lucide-rectangle-vertical"] = "rbxassetid://10734932081",
    ["lucide-recycle"] = "rbxassetid://10734932295",
    ["lucide-redo"] = "rbxassetid://10734932822",
    ["lucide-redo-2"] = "rbxassetid://10734932586",
    ["lucide-refresh-ccw"] = "rbxassetid://10734933056",
    ["lucide-refresh-cw"] = "rbxassetid://10734933222",
    ["lucide-refrigerator"] = "rbxassetid://10734933465",
    ["lucide-regex"] = "rbxassetid://10734933655",
    ["lucide-repeat"] = "rbxassetid://10734933966",
    ["lucide-repeat-1"] = "rbxassetid://10734933826",
    ["lucide-reply"] = "rbxassetid://10734934252",
    ["lucide-reply-all"] = "rbxassetid://10734934132",
    ["lucide-rewind"] = "rbxassetid://10734934347",
    ["lucide-rocket"] = "rbxassetid://10734934585",
    ["lucide-rocking-chair"] = "rbxassetid://10734939942",
    ["lucide-rotate-3d"] = "rbxassetid://10734940107",
    ["lucide-rotate-ccw"] = "rbxassetid://10734940376",
    ["lucide-rotate-cw"] = "rbxassetid://10734940654",
    ["lucide-rss"] = "rbxassetid://10734940825",
    ["lucide-ruler"] = "rbxassetid://10734941018",
    ["lucide-russian-ruble"] = "rbxassetid://10734941199",
    ["lucide-sailboat"] = "rbxassetid://10734941354",
    ["lucide-save"] = "rbxassetid://10734941499",
    ["lucide-scale"] = "rbxassetid://10734941912",
    ["lucide-scale-3d"] = "rbxassetid://10734941739",
    ["lucide-scaling"] = "rbxassetid://10734942072",
    ["lucide-scan"] = "rbxassetid://10734942565",
    ["lucide-scan-face"] = "rbxassetid://10734942198",
    ["lucide-scan-line"] = "rbxassetid://10734942351",
    ["lucide-scissors"] = "rbxassetid://10734942778",
    ["lucide-screen-share"] = "rbxassetid://10734943193",
    ["lucide-screen-share-off"] = "rbxassetid://10734942967",
    ["lucide-scroll"] = "rbxassetid://10734943448",
    ["lucide-search"] = "rbxassetid://10734943674",
    ["lucide-send"] = "rbxassetid://10734943902",
    ["lucide-separator-horizontal"] = "rbxassetid://10734944115",
    ["lucide-separator-vertical"] = "rbxassetid://10734944326",
    ["lucide-server"] = "rbxassetid://10734949856",
    ["lucide-server-cog"] = "rbxassetid://10734944444",
    ["lucide-server-crash"] = "rbxassetid://10734944554",
    ["lucide-server-off"] = "rbxassetid://10734944668",
    ["lucide-settings"] = "rbxassetid://10734950309",
    ["lucide-settings-2"] = "rbxassetid://10734950020",
    ["lucide-share"] = "rbxassetid://10734950813",
    ["lucide-share-2"] = "rbxassetid://10734950553",
    ["lucide-sheet"] = "rbxassetid://10734951038",
    ["lucide-shield"] = "rbxassetid://10734951847",
    ["lucide-shield-alert"] = "rbxassetid://10734951173",
    ["lucide-shield-check"] = "rbxassetid://10734951367",
    ["lucide-shield-close"] = "rbxassetid://10734951535",
    ["lucide-shield-off"] = "rbxassetid://10734951684",
    ["lucide-shirt"] = "rbxassetid://10734952036",
    ["lucide-shopping-bag"] = "rbxassetid://10734952273",
    ["lucide-shopping-cart"] = "rbxassetid://10734952479",
    ["lucide-shovel"] = "rbxassetid://10734952773",
    ["lucide-shower-head"] = "rbxassetid://10734952942",
    ["lucide-shrink"] = "rbxassetid://10734953073",
    ["lucide-shrub"] = "rbxassetid://10734953241",
    ["lucide-shuffle"] = "rbxassetid://10734953451",
    ["lucide-sidebar"] = "rbxassetid://10734954301",
    ["lucide-sidebar-close"] = "rbxassetid://10734953715",
    ["lucide-sidebar-open"] = "rbxassetid://10734954000",
    ["lucide-sigma"] = "rbxassetid://10734954538",
    ["lucide-signal"] = "rbxassetid://10734961133",
    ["lucide-signal-high"] = "rbxassetid://10734954807",
    ["lucide-signal-low"] = "rbxassetid://10734955080",
    ["lucide-signal-medium"] = "rbxassetid://10734955336",
    ["lucide-signal-zero"] = "rbxassetid://10734960878",
    ["lucide-siren"] = "rbxassetid://10734961284",
    ["lucide-skip-back"] = "rbxassetid://10734961526",
    ["lucide-skip-forward"] = "rbxassetid://10734961809",
    ["lucide-skull"] = "rbxassetid://10734962068",
    ["lucide-slack"] = "rbxassetid://10734962339",
    ["lucide-slash"] = "rbxassetid://10734962600",
    ["lucide-slice"] = "rbxassetid://10734963024",
    ["lucide-sliders"] = "rbxassetid://10734963400",
    ["lucide-sliders-horizontal"] = "rbxassetid://10734963191",
    ["lucide-smartphone"] = "rbxassetid://10734963940",
    ["lucide-smartphone-charging"] = "rbxassetid://10734963671",
    ["lucide-smile"] = "rbxassetid://10734964441",
    ["lucide-smile-plus"] = "rbxassetid://10734964188",
    ["lucide-snowflake"] = "rbxassetid://10734964600",
    ["lucide-sofa"] = "rbxassetid://10734964852",
    ["lucide-sort-asc"] = "rbxassetid://10734965115",
    ["lucide-sort-desc"] = "rbxassetid://10734965287",
    ["lucide-sparkles"] = "rbxassetid://10734966248",
    ["lucide-speaker"] = "rbxassetid://10734965419",
    ["lucide-sprout"] = "rbxassetid://10734965572",
    ["lucide-square"] = "rbxassetid://10734965702",
    ["lucide-star"] = "rbxassetid://10734966248",
    ["lucide-star-half"] = "rbxassetid://10734965897",
    ["lucide-star-off"] = "rbxassetid://10734966097",
    ["lucide-stethoscope"] = "rbxassetid://10734966384",
    ["lucide-sticker"] = "rbxassetid://10734972234",
    ["lucide-sticky-note"] = "rbxassetid://10734972463",
    ["lucide-stop-circle"] = "rbxassetid://10734972621",
    ["lucide-stretch-horizontal"] = "rbxassetid://10734972862",
    ["lucide-stretch-vertical"] = "rbxassetid://10734973130",
    ["lucide-strikethrough"] = "rbxassetid://10734973290",
    ["lucide-subscript"] = "rbxassetid://10734973457",
    ["lucide-sun"] = "rbxassetid://10734974297",
    ["lucide-sun-dim"] = "rbxassetid://10734973645",
    ["lucide-sun-medium"] = "rbxassetid://10734973778",
    ["lucide-sun-moon"] = "rbxassetid://10734973999",
    ["lucide-sun-snow"] = "rbxassetid://10734974130",
    ["lucide-sunrise"] = "rbxassetid://10734974522",
    ["lucide-sunset"] = "rbxassetid://10734974689",
    ["lucide-superscript"] = "rbxassetid://10734974850",
    ["lucide-swiss-franc"] = "rbxassetid://10734975024",
    ["lucide-switch-camera"] = "rbxassetid://10734975214",
    ["lucide-sword"] = "rbxassetid://10734975486",
    ["lucide-swords"] = "rbxassetid://10734975692",
    ["lucide-syringe"] = "rbxassetid://10734975932",
    ["lucide-table"] = "rbxassetid://10734976230",
    ["lucide-table-2"] = "rbxassetid://10734976097",
    ["lucide-tablet"] = "rbxassetid://10734976394",
    ["lucide-tag"] = "rbxassetid://10734976528",
    ["lucide-tags"] = "rbxassetid://10734976739",
    ["lucide-target"] = "rbxassetid://10734977012",
    ["lucide-tent"] = "rbxassetid://10734981750",
    ["lucide-terminal"] = "rbxassetid://10734982144",
    ["lucide-terminal-square"] = "rbxassetid://10734981995",
    ["lucide-text-cursor"] = "rbxassetid://10734982395",
    ["lucide-text-cursor-input"] = "rbxassetid://10734982297",
    ["lucide-thermometer"] = "rbxassetid://10734983134",
    ["lucide-thermometer-snowflake"] = "rbxassetid://10734982571",
    ["lucide-thermometer-sun"] = "rbxassetid://10734982771",
    ["lucide-thumbs-down"] = "rbxassetid://10734983359",
    ["lucide-thumbs-up"] = "rbxassetid://10734983629",
    ["lucide-ticket"] = "rbxassetid://10734983868",
    ["lucide-timer"] = "rbxassetid://10734984606",
    ["lucide-timer-off"] = "rbxassetid://10734984138",
    ["lucide-timer-reset"] = "rbxassetid://10734984355",
    ["lucide-toggle-left"] = "rbxassetid://10734984834",
    ["lucide-toggle-right"] = "rbxassetid://10734985040",
    ["lucide-tornado"] = "rbxassetid://10734985247",
    ["lucide-toy-brick"] = "rbxassetid://10747361919",
    ["lucide-train"] = "rbxassetid://10747362105",
    ["lucide-trash"] = "rbxassetid://10747362393",
    ["lucide-trash-2"] = "rbxassetid://10747362241",
    ["lucide-tree-deciduous"] = "rbxassetid://10747362534",
    ["lucide-tree-pine"] = "rbxassetid://10747362748",
    ["lucide-trees"] = "rbxassetid://10747363016",
    ["lucide-trending-down"] = "rbxassetid://10747363205",
    ["lucide-trending-up"] = "rbxassetid://10747363465",
    ["lucide-triangle"] = "rbxassetid://10747363621",
    ["lucide-trophy"] = "rbxassetid://10747363809",
    ["lucide-truck"] = "rbxassetid://10747364031",
    ["lucide-tv"] = "rbxassetid://10747364593",
    ["lucide-tv-2"] = "rbxassetid://10747364302",
    ["lucide-type"] = "rbxassetid://10747364761",
    ["lucide-umbrella"] = "rbxassetid://10747364971",
    ["lucide-underline"] = "rbxassetid://10747365191",
    ["lucide-undo"] = "rbxassetid://10747365484",
    ["lucide-undo-2"] = "rbxassetid://10747365359",
    ["lucide-unlink"] = "rbxassetid://10747365771",
    ["lucide-unlink-2"] = "rbxassetid://10747397871",
    ["lucide-unlock"] = "rbxassetid://10747366027",
    ["lucide-upload"] = "rbxassetid://10747366434",
    ["lucide-upload-cloud"] = "rbxassetid://10747366266",
    ["lucide-usb"] = "rbxassetid://10747366606",
    ["lucide-user"] = "rbxassetid://10747373176",
    ["lucide-user-check"] = "rbxassetid://10747371901",
    ["lucide-user-cog"] = "rbxassetid://10747372167",
    ["lucide-user-minus"] = "rbxassetid://10747372346",
    ["lucide-user-plus"] = "rbxassetid://10747372702",
    ["lucide-user-x"] = "rbxassetid://10747372992",
    ["lucide-users"] = "rbxassetid://10747373426",
    ["lucide-utensils"] = "rbxassetid://10747373821",
    ["lucide-utensils-crossed"] = "rbxassetid://10747373629",
    ["lucide-venetian-mask"] = "rbxassetid://10747374003",
    ["lucide-verified"] = "rbxassetid://10747374131",
    ["lucide-vibrate"] = "rbxassetid://10747374489",
    ["lucide-vibrate-off"] = "rbxassetid://10747374269",
    ["lucide-video"] = "rbxassetid://10747374938",
    ["lucide-video-off"] = "rbxassetid://10747374721",
    ["lucide-view"] = "rbxassetid://10747375132",
    ["lucide-voicemail"] = "rbxassetid://10747375281",
    ["lucide-volume"] = "rbxassetid://10747376008",
    ["lucide-volume-1"] = "rbxassetid://10747375450",
    ["lucide-volume-2"] = "rbxassetid://10747375679",
    ["lucide-volume-x"] = "rbxassetid://10747375880",
    ["lucide-wallet"] = "rbxassetid://10747376205",
    ["lucide-wand"] = "rbxassetid://10747376565",
    ["lucide-wand-2"] = "rbxassetid://10747376349",
    ["lucide-watch"] = "rbxassetid://10747376722",
    ["lucide-waves"] = "rbxassetid://10747376931",
    ["lucide-webcam"] = "rbxassetid://10747381992",
    ["lucide-wifi"] = "rbxassetid://10747382504",
    ["lucide-wifi-off"] = "rbxassetid://10747382268",
    ["lucide-wind"] = "rbxassetid://10747382750",
    ["lucide-wrap-text"] = "rbxassetid://10747383065",
    ["lucide-wrench"] = "rbxassetid://10747383470",
    ["lucide-x"] = "rbxassetid://10747384394",
    ["lucide-x-circle"] = "rbxassetid://10747383819",
    ["lucide-x-octagon"] = "rbxassetid://10747384037",
    ["lucide-x-square"] = "rbxassetid://10747384217",
    ["lucide-zoom-in"] = "rbxassetid://10747384552",
    ["lucide-zoom-out"] = "rbxassetid://10747384679",
}

Library.Icons = Icons

local function resolveIcon(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    if string.find(name, "rbxassetid://", 1, true) then
        return name
    end
    return Icons[name]
end

local function resolveLogo(src)
    if type(src) == "number" then src = tostring(src) end
    if type(src) ~= "string" or src == "" then return nil end
    if src:match("^%d+$") then return "rbxassetid://" .. src end
    if src:match("^rbxassetid://%d+$") or src:match("^rbxasset://") or src:match("^rbxthumb://") or src:match("^rbxgameasset://") then return src end
    return Icons[src]
end

local EnglishToVietnamese = {
    ["Car model status"] = "Trạng thái model xe",
    ["Car model credits"] = "Nguồn model xe",
    ["2025 Bugatti Bolide by 007. CC BY 4.0; simplified for NIER."] = "2025 Bugatti Bolide của 007. CC BY 4.0; đã tối ưu cho NIER.",
    ["Select All"] = "Chọn tất cả",
    ["Clear All"] = "Bỏ chọn tất cả",
    ["Dialog"] = "Hộp thoại",
    ["Prompt"] = "Yêu cầu nhập liệu",
    ["Number"] = "Số",
    ["Zoom"] = "Thu phóng",
    ["3D car is ready."] = "Model xe 3D đã sẵn sàng.",
    ["Enable Allow Mesh / Image APIs under Security to show the built-in car."] = "Bật Allow Mesh / Image APIs trong mục Security để hiện xe tích hợp.",
    ["Preparing the built-in car. Open the menu again if the car is not visible yet."] = "Đang chuẩn bị xe. Nếu xe chưa hiện, hãy mở lại menu.",
    ["3 of 8 ready"] = "3/8 người đã sẵn sàng",
    ["3D car intro"] = "Intro xe 3D",
    ["3D car (intro and backdrop)"] = "Xe 3D (intro và nền)",
    ["Enable the 3D car intro?"] = "Bật intro xe 3D?",
    ["Choose No on slower devices."] = "Máy yếu nên chọn Không.",
    ["The 3D car is off. No car assets are loaded."] = "Xe 3D đang tắt. Không tải model xe.",
    ["Activity states"] = "Trạng thái hoạt động",
    ["All synced"] = "Đã đồng bộ",
    ["Almost done"] = "Gần xong",
    ["Already up to date."] = "Không có thay đổi mới.",
    ["Amethyst"] = "Thạch anh tím",
    ["Animation"] = "Hiệu ứng",
    ["Apple"] = "Táo",
    ["Apply these changes?"] = "Áp dụng thay đổi?",
    ["Are you sure about this?"] = "Chắc chưa?",
    ["Are you sure?"] = "Bạn có chắc không?",
    ["Ask Yes / No"] = "Hỏi Có / Không",
    ["Ask with a bell icon"] = "Hỏi với icon chuông",
    ["Auto Save"] = "Tự động lưu",
    ["Banana"] = "Chuối",
    ["Basic"] = "Cơ bản",
    ["Basic Button"] = "Nút cơ bản",
    ["Basic Toggle"] = "Công tắc cơ bản",
    ["Blank"] = "Trống",
    ["BottomLeft"] = "Dưới trái",
    ["BottomRight"] = "Dưới phải",
    ["Bounce"] = "Nảy",
    ["Button + Icon"] = "Nút có icon",
    ["Button + Icon + Text Color"] = "Nút có icon và màu chữ",
    ["Button clicked!"] = "Đã bấm nút!",
    ["Button with an icon"] = "Nút kèm icon",
    ["Cancel"] = "Hủy",
    ["Car intro and sound"] = "Intro xe 3D và âm thanh",
    ["Cascade"] = "Xếp lớp",
    ["Change Team Color (UpdateTeamColor)"] = "Đổi màu nhấn",
    ["Cherry"] = "Anh đào",
    ["Choose a Preset Theme"] = "Chọn giao diện",

    ["Christmas"] = "Giáng sinh",
    ["Classic"] = "Cổ điển",
    ["Close"] = "Đóng",
    ["Close and Remove UI (Destroy)"] = "Đóng và xóa giao diện",
    ["Color Picker"] = "Bảng chọn màu",
    ["Color Picker (No Icon)"] = "Bảng chọn màu không icon",
    ["Color Selection"] = "Chọn màu",
    ["Config"] = "Cấu hình",
    ["Config reset"] = "Đã đặt lại cấu hình",
    ["Saved on the server"] = "Đã lưu trên máy chủ",
    ["Saving to the server…"] = "Đang lưu lên máy chủ…",
    ["Loading game settings…"] = "Đang tải cài đặt của game…",
    ["Loaded game settings"] = "Đã tải cài đặt của game",
    ["Server autosave is ready"] = "Đã sẵn sàng tự lưu lên máy chủ",
    ["Only saved this session"] = "Chỉ lưu trong phiên này",
    ["Server save unavailable"] = "Không thể lưu trên máy chủ",
    ["Server save failed; retrying"] = "Lưu chưa thành công, đang thử lại",
    ["Newer server settings; rejoin"] = "Có cấu hình mới hơn. Hãy vào lại game.",
    ["This clears the settings for this game."] = "Thao tác này xóa cài đặt của game hiện tại.",
    ["Settings reset. Reopen the menu to use defaults."] = "Đã đặt lại. Mở lại script để dùng mặc định.",
    ["Config restored"] = "Đã khôi phục cấu hình",
    ["Config saved"] = "Đã lưu cấu hình",
    ["Configuration saved"] = "Đã lưu cài đặt",
    ["Confirm"] = "Xác nhận",
    ["Confirmation"] = "Câu hỏi xác nhận",
    ["Content"] = "Nội dung",
    ["Continue"] = "Tiếp tục",
    ["Continue straight"] = "Đi thẳng",
    ["Controls"] = "Điều khiển",
    ["Cooldown"] = "Thời gian hồi",
    ["Could not reach the server"] = "Không thể kết nối máy chủ",
    ["Could not save the session configuration."] = "Không thể lưu cấu hình phiên.",
    ["Counter"] = "Bộ đếm",
    ["Crimson"] = "Đỏ thẫm",
    ["Crosscut"] = "Sọc chéo",

    ["Custom text color"] = "Màu chữ tùy chỉnh",
    ["Customize Island"] = "Tùy chỉnh Island",
    ["Cyberpunk"] = "Neon tương lai",
    ["Delete"] = "Xóa",
    ["Delete config?"] = "Xóa config?",


    ["Destination reached"] = "Đã tới điểm đến",
    ["Disabled. Use Save Now to save manually."] = "Đã tắt. Bấm Lưu ngay để lưu thủ công.",
    ["Done"] = "Xong",
    ["Dot"] = "Chấm",
    ["Download"] = "Tải xuống",
    ["Downloading"] = "Đang tải xuống",
    ["Downloading update"] = "Đang tải bản cập nhật",
    ["Dragon Fruit x3"] = "Thanh long ×3",
    ["Drop"] = "Rơi xuống",
    ["Dropdown"] = "Danh sách chọn",
    ["Dropdowns"] = "Danh sách lựa chọn",
    ["Dusk"] = "Hoàng hôn",

    ["Effect preview"] = "Xem thử hiệu ứng",
    ["Ember"] = "Than hồng",
    ["Enable notifications?"] = "Bật thông báo?",
    ["Enable sound and raise the volume first."] = "Bật âm thanh và tăng âm lượng để nghe thử.",
    ["Enabled. Changes are saved automatically."] = "Đã bật. Thay đổi sẽ tự lưu.",
    ["Enter a name"] = "Nhập tên",
    ["Enter text..."] = "Nhập văn bản…",
    ["Error"] = "Lỗi",
    ["Everything is up to date"] = "Mọi thứ đã cập nhật",
    ["Fade"] = "Mờ dần",
    ["Failed"] = "Không thành công",
    ["Failure"] = "Thất bại",
    ["Forest"] = "Rừng",
    ["Full"] = "Đầy đủ",
    ["General settings"] = "Cài đặt chung",
    ["Glide"] = "Lướt nhẹ",
    ["Glitch"] = "Nhiễu",
    ["Gold"] = "Vàng kim",
    ["Grape"] = "Nho",
    ["Graphite"] = "Than chì",
    ["Halloween"] = "Halloween",
    ["Hide Window for 2 Seconds (Hide/Show)"] = "Ẩn cửa sổ trong 2 giây",
    ["Hide activity"] = "Ẩn hoạt động",
    ["Icon"] = "Biểu tượng",
    ["Idle icon image"] = "Ảnh icon khi nghỉ",
    ["Idle marker"] = "Dấu hiệu khi nghỉ",
    ["Idle pulse"] = "Nhịp nhẹ khi nghỉ",
    ["Idle width"] = "Chiều rộng khi nghỉ",
    ["Info"] = "Thông tin",
    ["Input Fields"] = "Trường nhập liệu",
    ["Inputs"] = "Nhập liệu",
    ["Instant"] = "Tức thì",
    ["Interface accent"] = "Màu nhấn giao diện",
    ["Island Animation"] = "Hiệu ứng chuyển cảnh Island",
    ["Island animation"] = "Hiệu ứng chuyển cảnh Island",
    ["Island effects"] = "Hiệu ứng Island",
    ["Joining the server..."] = "Đang vào máy chủ…",
    ["Label: Heading"] = "Nhãn: Tiêu đề",
    ["Language"] = "Ngôn ngữ",
    ["Lavender"] = "Oải hương",
    ["Loading"] = "Đang tải",
    ["Low connection"] = "Kết nối yếu",
    ["Mango"] = "Xoài",
    ["Match found"] = "Đã tìm thấy trận",
    ["Matrix"] = "Ma trận",
    ["Mobile button style"] = "Kiểu nút cho điện thoại",
    ["Morph"] = "Biến hình",
    ["Moss"] = "Rêu",
    ["Multi Dropdown"] = "Danh sách chọn nhiều",

    ["Name"] = "Tên",
    ["Navigation"] = "Điều hướng",
    ["No"] = "Không",
    ["Noir"] = "Đen",
    ["None"] = "Không có",
    ["Notification"] = "Thông báo",
    ["Notification Animation"] = "Hiệu ứng thông báo",
    ["Notification Position"] = "Vị trí thông báo",
    ["Notify (Notification Message)"] = "Thử thông báo",
    ["Number Textbox"] = "Ô nhập số",
    ["OFF"] = "TẮT",
    ["OK"] = "Đồng ý",
    ["ON"] = "BẬT",
    ["Obsidian"] = "Đá núi lửa",
    ["Off"] = "Tắt",
    ["Olive"] = "Ô liu",
    ["Open"] = "Mở",
    ["Open Settings"] = "Mở cài đặt",
    ["Options"] = "Tùy chọn",
    ["Orange"] = "Cam",
    ["Overall UI Scale (%)"] = "Tỷ lệ giao diện (%)",
    ["Page Transition"] = "Chuyển tab",
    ["Paper"] = "Giấy",
    ["Pause"] = "Tạm dừng",
    ["Pickers"] = "Bộ chọn",
    ["Ping is higher than usual"] = "Độ trễ cao hơn bình thường",
    ["Pinstripe"] = "Sọc dọc",
    ["Please wait"] = "Vui lòng chờ",
    ["Pop"] = "Nảy nhẹ",
    ["Position"] = "Vị trí",
    ["Preset Themes"] = "Giao diện có sẵn",
    ["Press a key... (Esc = cancel)"] = "Nhấn một phím… (Esc để hủy)",
    ["Press growth (%)"] = "Độ phồng khi chạm (%)",
    ["Preview"] = "Bản xem thử",
    ["Preview Island effects"] = "Thử hiệu ứng Island",
    ["Preview an icon from the library."] = "Thử icon có sẵn trong thư viện.",
    ["Progress"] = "Tiến độ",
    ["Progress reached 100%."] = "Thanh tiến độ đã đạt 100%.",
    ["Purchase"] = "Mua hàng",
    ["Purchase successful"] = "Mua thành công",
    ["Purchased"] = "Đã mua",

    ["Red Label"] = "Nhãn đỏ",
    ["Reset Config"] = "Đặt lại cấu hình",
    ["Reset config?"] = "Đặt lại cấu hình?",
    ["Restart to apply"] = "Khởi động lại để áp dụng",
    ["Restore Island defaults"] = "Khôi phục tùy chỉnh Island",
    ["Results"] = "Kết quả",
    ["Resume"] = "Tiếp tục đếm",
    ["Return to idle"] = "Về trạng thái nghỉ",
    ["Rise"] = "Trồi lên",
    ["Rounded"] = "Bo tròn",
    ["Run progress"] = "Chạy tiến độ",
    ["Run the preview?"] = "Chạy bản xem thử?",
    ["Running"] = "Đang chạy",
    ["Sakura"] = "Hoa anh đào",
    ["Save All Settings (SaveConfiguration)"] = "Lưu toàn bộ cài đặt",
    ["Save Now"] = "Lưu ngay",
    ["Save failed"] = "Lưu thất bại",
    ["Saved successfully"] = "Đã lưu",
    ["Saving is paused after a reset. Re-run the script."] = "Đã tạm dừng lưu sau khi đặt lại. Hãy chạy lại script.",
    ["Search"] = "Tìm kiếm",
    ["Search..."] = "Tìm kiếm…",
    ["Session saving is unavailable."] = "Không thể lưu trong phiên này.",
    ["Settings reset. Reopen the menu to use defaults."] = "Đã xóa cài đặt phiên. Chạy lại script để dùng mặc định.",

    ["Settings"] = "Cài đặt",
    ["Shutter"] = "Màn chớp",
    ["Slide"] = "Trượt",
    ["Slide Left"] = "Trượt trái",
    ["Slider"] = "Thanh trượt đơn",
    ["Slider (No Icon/Flag)"] = "Thanh trượt không icon/biến",
    ["Sliders"] = "Thanh trượt",
    ["Slight left"] = "Chếch trái",
    ["Soft"] = "Nhẹ",
    ["Soft/Off in Settings takes priority."] = "Chế độ Nhẹ/Tắt trong Settings được ưu tiên.",
    ["Something went wrong"] = "Có lỗi xảy ra",
    ["Sound"] = "Âm thanh",
    ["Sound Volume (%)"] = "Âm lượng (%)",
    ["Car backdrop visibility (%)"] = "Độ rõ xe nền (%)",
    ["Spring"] = "Đàn hồi",
    ["Status"] = "Trạng thái",
    ["Step 1 of 3"] = "Bước 1/3",
    ["Step 2 of 3"] = "Bước 2/3",
    ["Step 3 of 3"] = "Bước 3/3",
    ["Stop"] = "Dừng",
    ["Stretch"] = "Kéo giãn",
    ["Success"] = "Thành công",
    ["Sunset"] = "Ráng chiều",
    ["Syncing data"] = "Đang đồng bộ dữ liệu",
    ["Test UI sound"] = "Nghe thử âm thanh",
    ["Textbox"] = "Ô nhập văn bản",

    ["The main config was unreadable. Loaded the backup instead."] = "Không đọc được cấu hình chính. Đã dùng bản sao lưu.",
    ["This cannot be undone."] = "Không thể hoàn tác.",
    ["This clears the settings for this game."] = "Thao tác này xóa cài đặt và bản sao lưu trong phiên hiện tại.",
    ["This is a notification message"] = "Đây là thông báo mẫu",

    ["Time is almost up"] = "Sắp hết giờ",
    ["Time's up"] = "Hết giờ",
    ["Timed out: No."] = "Hết giờ: chọn Không.",
    ["Timer"] = "Hẹn giờ",
    ["Timer (8s)"] = "Hẹn giờ (8 giây)",
    ["Title"] = "Tiêu đề",
    ["Toggle + Flag (Save Value)"] = "Công tắc lưu giá trị",
    ["Toggle + Icon"] = "Công tắc có icon",
    ["Toggle Button Size (%)"] = "Kích thước nút mở (%)",
    ["Toggle Key"] = "Phím mở/ẩn",
    ["Top offset"] = "Cách mép trên",
    ["TopLeft"] = "Trên trái",
    ["TopRight"] = "Trên phải",
    ["Transparency (%)"] = "Độ trong suốt (%)",
    ["Turn right"] = "Rẽ phải",
    ["Twilight"] = "Chạng vạng",
    ["UI sound"] = "Âm thanh UI",
    ["Update ready"] = "Bản cập nhật đã sẵn sàng",
    ["Waiting"] = "Đang chờ",
    ["Waiting for players"] = "Đang chờ người chơi",
    ["Waiting..."] = "Đang chờ…",
    ["Waiting…"] = "Đang chờ…",
    ["Warning"] = "Cảnh báo",
    ["Window API"] = "API cửa sổ",
    ["Window Animation"] = "Hiệu ứng cửa sổ",
    ["Wine"] = "Đỏ rượu",
    ["Working"] = "Đang xử lý",
    ["Working..."] = "Đang xử lý…",
    ["Yes"] = "Có",
    ["You chose No."] = "Bạn chọn Không.",
    ["You chose Yes."] = "Bạn chọn Có.",
    ["You have arrived"] = "Bạn đã đến nơi",
    ["Your changes were applied"] = "Đã áp dụng thay đổi",
    ["finished"] = "đã kết thúc",
    ["lucide-activity"] = "Nhịp",
    ["lucide-bell"] = "Chuông",
    ["lucide-heart"] = "Trái tim",
    ["lucide-star"] = "Ngôi sao",
    ["onto Main Street"] = "vào đường Main",
    ["then arrive"] = "rồi tới nơi",
    ["toward Market Square"] = "về phía quảng trường Market",
}
local VietnameseToEnglish = {}
for english, vietnamese in pairs(EnglishToVietnamese) do
    VietnameseToEnglish[vietnamese] = english
end
local function localeCode(code)
    if type(code) ~= "string" then return nil end
    local lower = string.lower(code)
    if lower == "vi" or lower == "vi-vn" or lower == "vietnamese" or code == "Tiếng Việt" then return "vi" end
    if lower == "en" or lower == "en-us" or lower == "en-gb" or lower == "english" then return "en" end
    return nil
end

local function makeLocalizer(initial, custom)
    local locale = { code = initial, records = setmetatable({}, { __mode = "k" }) }
    function locale.translate(value)
        if type(value) ~= "string" or value == "" then return value end
        local to = locale.code
        local customDict = type(custom) == "table" and custom[to] or nil
        if type(customDict) == "table" and type(customDict[value]) == "string" then return customDict[value] end
        local dict = to == "vi" and EnglishToVietnamese or VietnameseToEnglish
        if dict[value] then return dict[value] end
        local key = value:match("^Press %[%s*(.-)%s*%] to hide GUI$") or value:match("^Nhấn %[%s*(.-)%s*%] để ẩn giao diện$")
        if key then
            return (to == "vi" and "Nhấn [ %s ] để ẩn giao diện" or "Press [ %s ] to hide GUI"):format(key)
        end
        local title = value:match("^(.-) finished$") or value:match("^(.-) đã kết thúc$")
        if title then return locale.translate(title) .. (to == "vi" and " đã kết thúc" or " finished") end
        local updated = value:match("^Updated (%d%d:%d%d:%d%d)$")
        if updated and to == "vi" then return "Cập nhật " .. updated end
        local prefix, separator, tail = value:match("^(.-)(%s*:%s*)(.*)$")
        if prefix and prefix ~= "" and (EnglishToVietnamese[prefix] or VietnameseToEnglish[prefix] or (type(customDict) == "table" and customDict[prefix])) then
            local rendered = locale.translate(tail)
            if rendered == tail and tail:find(", ", 1, true) then
                local items = string.split(tail, ", ")
                for i, item in ipairs(items) do items[i] = locale.translate(item) end
                rendered = table.concat(items, ", ")
            end
            return locale.translate(prefix) .. separator .. rendered
        end
        return value
    end
    function locale.set(node, property, raw)
        local record = locale.records[node]
        if not record then record = {}; locale.records[node] = record end
        record[property] = raw
        node[property] = locale.translate(raw)
    end
    function locale.apply()
        for node, slots in pairs(locale.records) do
            if node.Parent then
                for prop, raw in pairs(slots) do
                    node[prop] = locale.translate(raw)
                end
            end
        end
    end
    return locale
end

local Translations = {
    en = {
        PresetHeader = "Preset Themes",
        PresetLabel = "Choose a Preset Theme",
        TransparencyLabel = "Transparency (%)",
        OverallScaleLabel = "Overall UI Scale (%)",
        ToggleButtonScaleLabel = "Toggle Button Size (%)",
        ToggleKeyLabel = "Toggle Key",
        PressKey = "Press a key... (Esc = cancel)",
        MobileStyleLabel = "Mobile button style",
        SoundVolumeLabel = "Sound Volume (%)",
        PageAnimationLabel = "Page Transition",
        OpenCloseAnimationLabel = "Window Animation",
    },
}

local Presets = {
    Paper = { Paper = { 204, 198, 174 }, Row = { 172, 166, 149 }, Input = { 226, 220, 198 }, Accent = { 54, 50, 44 }, Ink = { 72, 66, 52 }, Cream = { 252, 248, 220 }, Line = { 158, 152, 129 }, Team = { 120, 110, 80 } },
    Dusk = { Paper = { 196, 184, 170 }, Row = { 172, 158, 144 }, Input = { 228, 216, 204 }, Accent = { 70, 52, 58 }, Ink = { 70, 54, 56 }, Cream = { 244, 232, 222 }, Line = { 150, 134, 124 }, Team = { 150, 90, 100 } },
    Moss = { Paper = { 198, 202, 176 }, Row = { 172, 178, 148 }, Input = { 224, 230, 200 }, Accent = { 46, 60, 44 }, Ink = { 52, 64, 48 }, Cream = { 236, 242, 218 }, Line = { 146, 154, 124 }, Team = { 90, 130, 80 } },
    Gold = { Paper = { 222, 205, 158 }, Row = { 204, 181, 123 }, Input = { 244, 232, 194 }, Accent = { 132, 91, 20 }, Ink = { 86, 62, 24 }, Cream = { 255, 247, 215 }, Line = { 184, 151, 79 }, Team = { 218, 165, 32 } },
    Sakura = { Paper = { 236, 208, 212 }, Row = { 214, 184, 190 }, Input = { 248, 230, 232 }, Accent = { 92, 52, 62 }, Ink = { 96, 56, 66 }, Cream = { 255, 244, 244 }, Line = { 190, 150, 158 }, Team = { 200, 100, 120 } },
    Lavender = { Paper = { 212, 204, 230 }, Row = { 184, 174, 210 }, Input = { 234, 228, 246 }, Accent = { 58, 46, 90 }, Ink = { 66, 54, 98 }, Cream = { 248, 244, 255 }, Line = { 164, 152, 194 }, Team = { 130, 100, 190 } },
    Graphite = { Paper = { 36, 38, 42 }, Row = { 52, 55, 60 }, Input = { 24, 25, 28 }, Accent = { 206, 116, 40 }, Ink = { 236, 238, 242 }, Cream = { 250, 250, 252 }, Line = { 76, 80, 88 }, Team = { 240, 150, 60 } },
    Forest = { Paper = { 16, 32, 22 }, Row = { 26, 52, 36 }, Input = { 10, 21, 14 }, Accent = { 46, 140, 78 }, Ink = { 226, 246, 230 }, Cream = { 242, 255, 244 }, Line = { 50, 92, 64 }, Team = { 120, 220, 130 } },
    Matrix = { Paper = { 6, 14, 8 }, Row = { 12, 30, 16 }, Input = { 3, 8, 4 }, Accent = { 0, 150, 52 }, Ink = { 150, 255, 170 }, Cream = { 214, 255, 224 }, Line = { 20, 84, 36 }, Team = { 0, 255, 90 } },
    Twilight = { Paper = { 30, 16, 36 }, Row = { 50, 28, 60 }, Input = { 19, 10, 23 }, Accent = { 190, 84, 146 }, Ink = { 250, 230, 246 }, Cream = { 255, 242, 252 }, Line = { 104, 56, 112 }, Team = { 255, 150, 200 } },
    Cyberpunk = { Paper = { 16, 12, 28 }, Row = { 32, 20, 52 }, Input = { 9, 7, 18 }, Accent = { 210, 30, 140 }, Ink = { 236, 226, 255 }, Cream = { 250, 240, 255 }, Line = { 84, 40, 116 }, Team = { 255, 222, 40 } },
    Sunset = { Paper = { 34, 18, 32 }, Row = { 58, 30, 48 }, Input = { 22, 11, 20 }, Accent = { 220, 92, 78 }, Ink = { 255, 230, 220 }, Cream = { 255, 240, 230 }, Line = { 110, 56, 84 }, Team = { 255, 170, 90 } },
    Ember = { Paper = { 26, 18, 16 }, Row = { 48, 30, 26 }, Input = { 16, 10, 9 }, Accent = { 206, 84, 32 }, Ink = { 252, 232, 220 }, Cream = { 255, 244, 234 }, Line = { 96, 56, 46 }, Team = { 255, 140, 60 } },
    Obsidian = { Paper = { 18, 18, 20 }, Row = { 32, 32, 36 }, Input = { 10, 10, 12 }, Accent = { 150, 150, 162 }, Ink = { 235, 235, 240 }, Cream = { 250, 250, 252 }, Line = { 62, 62, 70 }, Team = { 230, 230, 236 } },
    Noir = { Paper = { 12, 12, 12 }, Row = { 26, 24, 22 }, Input = { 6, 6, 6 }, Accent = { 176, 138, 54 }, Ink = { 240, 232, 214 }, Cream = { 252, 246, 232 }, Line = { 70, 62, 48 }, Team = { 222, 184, 80 } },
    Olive = { Paper = { 24, 26, 14 }, Row = { 42, 46, 24 }, Input = { 15, 17, 8 }, Accent = { 112, 126, 36 }, Ink = { 240, 244, 220 }, Cream = { 252, 255, 236 }, Line = { 80, 88, 44 }, Team = { 186, 204, 70 } },
    Wine = { Paper = { 32, 12, 24 }, Row = { 56, 22, 42 }, Input = { 20, 7, 15 }, Accent = { 150, 32, 80 }, Ink = { 250, 226, 236 }, Cream = { 255, 240, 246 }, Line = { 100, 42, 72 }, Team = { 230, 90, 140 } },
    Crimson = { Paper = { 28, 14, 18 }, Row = { 50, 24, 30 }, Input = { 18, 8, 11 }, Accent = { 190, 36, 60 }, Ink = { 250, 228, 230 }, Cream = { 255, 242, 242 }, Line = { 104, 44, 54 }, Team = { 255, 90, 110 } },
    Amethyst = { Paper = { 26, 18, 40 }, Row = { 44, 32, 68 }, Input = { 16, 11, 26 }, Accent = { 140, 90, 220 }, Ink = { 240, 230, 255 }, Cream = { 248, 242, 255 }, Line = { 88, 66, 128 }, Team = { 190, 140, 255 } },
    Mocha = { Paper = { 30, 22, 18 }, Row = { 52, 38, 30 }, Input = { 19, 13, 10 }, Accent = { 168, 118, 72 }, Ink = { 250, 236, 220 }, Cream = { 255, 246, 232 }, Line = { 96, 72, 54 }, Team = { 222, 170, 110 } },
    Christmas = { Paper = { 24, 52, 38 }, Row = { 36, 72, 54 }, Input = { 15, 36, 27 }, Accent = { 214, 40, 48 }, Ink = { 244, 248, 238 }, Cream = { 255, 250, 238 }, Line = { 74, 118, 92 }, Team = { 255, 214, 92 } },
    Halloween = { Paper = { 28, 20, 32 }, Row = { 48, 30, 48 }, Input = { 18, 13, 23 }, Accent = { 255, 112, 28 }, Ink = { 245, 221, 255 }, Cream = { 255, 239, 214 }, Line = { 112, 62, 102 }, Team = { 173, 255, 66 } },
}
local PresetOrder = { "Paper", "Gold", "Dusk", "Sakura", "Lavender", "Moss", "Obsidian", "Graphite", "Noir", "Forest", "Olive", "Matrix", "Twilight", "Amethyst", "Cyberpunk", "Wine", "Crimson", "Sunset", "Ember", "Mocha", "Halloween", "Christmas" }
Library.Presets = Presets

local FontPresets = {}
for _, fontEnum in ipairs(Enum.Font:GetEnumItems()) do
    local name = fontEnum.Name
    local okBold, boldEnum = pcall(function()
        return Enum.Font[name .. "Bold"]
    end)
    FontPresets[name] = { Regular = fontEnum, Bold = (okBold and boldEnum) or fontEnum }
end

local function new(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props) do
        inst[k] = v
    end
    if parent then
        inst.Parent = parent
    end

    if Library._onNew then
        Library._onNew(inst, class, props)
    end
    return inst
end

local function tw(inst, dur, props)
    if not dur or dur <= 0 then
        for k, v in pairs(props) do
            inst[k] = v
        end
        return
    end
    TweenService:Create(inst, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function c3(t)
    return Color3.fromRGB(t[1], t[2], t[3])
end

local function arr(c)
    return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local function isPointer(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

local function joinList(list)
    local t = {}
    for i, v in ipairs(list) do
        t[i] = tostring(v)
    end
    return table.concat(t, ", ")
end

local function toHex(c)
    local function b(n)
        return string.format("%02X", math.clamp(math.floor(n * 255 + 0.5), 0, 255))
    end
    return "#" .. b(c.R) .. b(c.G) .. b(c.B)
end

function Library:CreateWindow(WindowName, Config)
    Config = Config or {}
    local windowId
    WindowName, windowId = resolveWindowBrand(WindowName, Config.WindowId)
    mountOwnedGui(windowId)

    local ToggleConfig = Config.ToggleConfig or {}
    local isFirstTab = true

    local connections = {}
    local function connect(signal, fn)
        local c = signal:Connect(fn)
        table.insert(connections, c)
        return c
    end

    local Theme = {}
    local function loadPreset(p)
        for token, v in pairs(p) do
            Theme[token] = c3(v)
        end
    end
    loadPreset(Presets.Paper)
    if type(Config.Theme) == "string" and Presets[Config.Theme] then
        loadPreset(Presets[Config.Theme])
    end
    local function cfgColor(key, token)
        if typeof(Config[key]) == "Color3" then
            Theme[token] = Config[key]
        end
    end
    cfgColor("BackgroundColor", "Paper")
    cfgColor("ElementColor", "Row")
    cfgColor("ButtonColor", "Row")
    cfgColor("InputColor", "Input")
    cfgColor("ThemeColor", "Accent")
    cfgColor("CategoryColor", "Accent")
    cfgColor("TextColor", "Ink")
    cfgColor("TeamColor", "Team")

    local GTrans = math.clamp(Config.ElementTransparency or 0.08, 0, 0.9)
    local FontScale = Config.FontScale or 1
    local OverallScalePercent = math.clamp(tonumber(Config.OverallScale) or 100, 70, 130)
    local ToggleButtonScalePercent = math.clamp(tonumber(Config.ToggleButtonScale) or 100, 50, 180)
    local mainUIScale, stripUIScale, toggleUIScale
    local FontFamily = (Config.FontFamily and FontPresets[Config.FontFamily]) and Config.FontFamily or "Gotham"
    local Language = localeCode(Config.Language or Config.IslandLanguage) or "en"
    local StripAnim = Config.StripAnimation ~= false

    local PageAnimationOrder = { "Pop", "Cascade", "Glitch", "Slide Left" }

    local OpenCloseAnimationOrder = { "Classic", "Shutter", "Pinstripe", "Crosscut" }

    local function containsOption(options, value)
        for _, option in ipairs(options) do
            if option == value then return true end
        end
        return false
    end
    local PageAnimation = "Pop"
    local OpenCloseAnimation = "Classic"
    local NotifyAnimationOrder = { "Slide", "Rise", "Drop", "Pop", "Fade", "Bounce" }
    local NotifyPositionOrder = { "BottomLeft", "BottomRight", "TopLeft", "TopRight" }
    local NotifyAnimation = containsOption(NotifyAnimationOrder, Config.NotifyAnimation) and Config.NotifyAnimation or "Slide"
    local NotifyPosition = containsOption(NotifyPositionOrder, Config.NotifyPosition) and Config.NotifyPosition or "BottomLeft"
    local IslandEnabled = Config.DynamicIsland ~= false
    -- AppleHub uses one explicit device choice; old game scripts passed false/false
    -- before the prompt was implemented. Non-AppleHub callers retain the legacy API.
    local CarPolicy = {
        managed = windowId == HUB_WINDOW_ID and Config.CarIntroMode ~= "off",
        disabled = Config.CarIntroMode == "off",
    }
    CarPolicy.prompt = not CarPolicy.disabled and (CarPolicy.managed or Config.CarIntroPrompt == true)
    local CarIntroEnabled = not CarPolicy.disabled and not CarPolicy.prompt and Config.CarIntro ~= false
    local carSetting
    local CarBackdropStrength = math.clamp(tonumber(Config.CarBackdropStrength) or 0.74, 0.15, 0.90)
    if type(Config.SoundAssets) == "table" then
        for name, asset in pairs(Config.SoundAssets) do Library:SetSoundAsset(name, asset) end
    end
    if type(Config.SoundEnabled) == "boolean" then Library:SetSoundEnabled(Config.SoundEnabled) end
    local IslandAnimationOrder = { "Spring", "Stretch", "Drop", "Morph", "Bounce", "Fade", "Glide", "Instant" }
    local IslandAnimation = containsOption(IslandAnimationOrder, Config.IslandAnimation) and Config.IslandAnimation or "Spring"
    local IslandEffectOrder = { "Full", "Soft", "Off" }
    local IslandMarkerOrder = { "Dot", "Icon", "Blank" }
    local function fit(value, fallback, min, max)
        local n = tonumber(value)
        if not n or n ~= n or n == math.huge or n == -math.huge then return fallback end
        return math.clamp(n, min, max)
    end
    local islandDefaults = {
        Effects = containsOption(IslandEffectOrder, Config.IslandEffects) and Config.IslandEffects or "Full",
        Marker = containsOption(IslandMarkerOrder, Config.IslandIdleMarker) and Config.IslandIdleMarker or "Dot",
        IdleIcon = resolveLogo(Config.IslandIdleIcon) and Config.IslandIdleIcon or "lucide-activity",
        IdleWidth = fit(Config.IslandIdleWidth, 84, 54, 180),
        Offset = fit(Config.IslandOffset, 5, 0, 80),
        PressPercent = fit(Config.IslandPressPercent, 5, 0, 12),
        IdlePulse = Config.IslandIdleBounce ~= false,
    }
    local IslandOptions = table.clone(islandDefaults)
    local function loadIslandOptions(o)
        if type(o) ~= "table" then return end
        local opts = IslandOptions
        if containsOption(IslandEffectOrder, o.Effects) then opts.Effects = o.Effects end
        if containsOption(IslandMarkerOrder, o.Marker) then opts.Marker = o.Marker end
        if resolveLogo(o.IdleIcon) then opts.IdleIcon = o.IdleIcon end
        opts.IdleWidth = fit(o.IdleWidth, opts.IdleWidth, 54, 180)
        opts.Offset = fit(o.Offset, opts.Offset, 0, 80)
        opts.PressPercent = fit(o.PressPercent, opts.PressPercent, 0, 12)
        if type(o.IdlePulse) == "boolean" then opts.IdlePulse = o.IdlePulse end
    end
    local AS = { enabled = Config.AutoSave ~= false }
    StripAnim = true
    local CurrentPreset = (type(Config.Theme) == "string" and Presets[Config.Theme]) and Config.Theme or "Paper"
    local BorderEnabled = Config.BorderEnabled ~= false
    local BgImage = Config.BackgroundImage or ""
    local BgImageTransparency = Config.BackgroundImageTransparency or 0.5
    local BgImageEnabled = BgImage ~= ""
    if Config.BackgroundImageEnabled ~= nil then
        BgImageEnabled = Config.BackgroundImageEnabled
    end

    local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
    local MobileStyleOrder = { "Rounded" }
    local function validStyle(name)
        for _, n in ipairs(MobileStyleOrder) do
            if n == name then return true end
        end
        return false
    end
    local MobileStyle = validStyle(Config.MobileButtonStyle) and Config.MobileButtonStyle or "Rounded"

    local toggleKey = Config.ToggleKey
    if toggleKey == nil then
        toggleKey = Enum.KeyCode.RightShift
    end
    local listeningKey = false

    ConfigFileName = BaseConfigFileName
    if type(Config.ConfigName) == "string" and Config.ConfigName ~= "" then
        ConfigFileName = "NIER_" .. (Config.ConfigName:gsub("[^%w_%-]", "_")) .. ".json"
    end
    if Config.PerGameConfig then
        ConfigFileName = (ConfigFileName:gsub("%.json$", "")) .. "_" .. tostring(game.PlaceId) .. ".json"
    end
    if Config.CloudSync ~= false then Cloud.bootstrap(ConfigFileName) else Cloud.statusTo("session") end
    local savedSize, savedPos, savedFlags, savedTheme, loadedFromBackup = LoadConfig()
    if CarPolicy.managed then carSetting = AppleHubCarPreference.read() end
    if not CarPolicy.disabled then
        if type(carSetting) ~= "boolean" and type(savedTheme) == "table" then carSetting = savedTheme.CarIntroEnabled end
        if type(carSetting) ~= "boolean" then carSetting = Cloud.legacy end
        if type(carSetting) ~= "boolean" and Cloud.saved ~= false then carSetting = playerGui:GetAttribute(CarPreference.Legacy) end
        if type(carSetting) ~= "boolean" and not Cloud.remote then carSetting = LocalPlayer:GetAttribute(CarPreference.Name) end
    end
    if type(carSetting) == "boolean" then
        CarIntroEnabled = carSetting
        if CarPolicy.managed and type(AppleHubCarPreference.read()) ~= "boolean" then AppleHubCarPreference.write(carSetting) end
    else
        carSetting = nil
    end
    if type(savedTheme) == "table" then
        if validStyle(savedTheme.MobileStyle) then MobileStyle = savedTheme.MobileStyle end
        if type(savedTheme.PresetName) == "string" and Presets[savedTheme.PresetName] then CurrentPreset = savedTheme.PresetName end
        if containsOption(PageAnimationOrder, savedTheme.PageAnimation) then PageAnimation = savedTheme.PageAnimation end
        if containsOption(OpenCloseAnimationOrder, savedTheme.OpenCloseAnimation) then OpenCloseAnimation = savedTheme.OpenCloseAnimation end
        if containsOption(NotifyAnimationOrder, savedTheme.NotifyAnimation) then NotifyAnimation = savedTheme.NotifyAnimation end
        if containsOption(NotifyPositionOrder, savedTheme.NotifyPosition) then NotifyPosition = savedTheme.NotifyPosition end
        if type(savedTheme.IslandEnabled) == "boolean" then IslandEnabled = savedTheme.IslandEnabled end
        if containsOption(IslandAnimationOrder, savedTheme.IslandAnimation) then IslandAnimation = savedTheme.IslandAnimation end
        loadIslandOptions(savedTheme.IslandOptions)
        CarBackdropStrength = fit(savedTheme.CarBackdropStrength, CarBackdropStrength, 0.15, 0.90)
        if Config.CompactReadability then CarBackdropStrength = math.min(CarBackdropStrength, 0.22) end
        if type(savedTheme.SoundEnabled) == "boolean" then Library:SetSoundEnabled(savedTheme.SoundEnabled) end
        if type(savedTheme.AutoSave) == "boolean" then AS.enabled = savedTheme.AutoSave end
        StripAnim = true
        if toggleKey ~= false and type(savedTheme.ToggleKey) == "string" then
            local okK, keyEnum = pcall(function()
                return Enum.KeyCode[savedTheme.ToggleKey]
            end)
            if okK and keyEnum then toggleKey = keyEnum end
        end
        if type(savedTheme.Colors) == "table" then
            for token, v in pairs(savedTheme.Colors) do
                if Theme[token] and type(v) == "table" and v[3] then
                    Theme[token] = c3(v)
                end
            end
        end
        if savedTheme.Transparency ~= nil then GTrans = savedTheme.Transparency end
        if savedTheme.FontScale ~= nil then FontScale = savedTheme.FontScale end
        if savedTheme.OverallScalePercent ~= nil then
            OverallScalePercent = math.clamp(tonumber(savedTheme.OverallScalePercent) or 100, 70, 130)
        end
        if savedTheme.ToggleButtonScalePercent ~= nil then
            ToggleButtonScalePercent = math.clamp(tonumber(savedTheme.ToggleButtonScalePercent) or 100, 50, 180)
        end
        if savedTheme.FontFamily and FontPresets[savedTheme.FontFamily] then FontFamily = savedTheme.FontFamily end
        if not Config.ManageLanguageExternally then Language = localeCode(savedTheme.Language) or Language end
        if savedTheme.BorderEnabled ~= nil then BorderEnabled = savedTheme.BorderEnabled end
        if savedTheme.BackgroundImage ~= nil then BgImage = savedTheme.BackgroundImage end
        if savedTheme.BackgroundImageTransparency ~= nil then BgImageTransparency = savedTheme.BackgroundImageTransparency end
        if savedTheme.BackgroundImageEnabled ~= nil then BgImageEnabled = savedTheme.BackgroundImageEnabled end
        if savedTheme.SoundVolume ~= nil then
            Library.SoundVolume = math.clamp(tonumber(savedTheme.SoundVolume) or 1, 0, 1)
        end
    end
    local SavedFlags = Config.ManageFlagsExternally and {} or (savedFlags or {})
    local l10n = makeLocalizer(Language, Config.Translations)
    local rawNew = new
    local function new(class, props, parent)
        local node = rawNew(class, props, parent)
        if (class == "TextLabel" or class == "TextButton") and type(props.Text) == "string" then
            l10n.set(node, "Text", props.Text)
        elseif class == "TextBox" and type(props.PlaceholderText) == "string" then
            l10n.set(node, "PlaceholderText", props.PlaceholderText)
        end
        return node
    end

    local themed, lookers, glass = {}, {}, {}

    local function resolve(spec)
        if type(spec) == "function" then
            return spec(Theme)
        end
        return Theme[spec]
    end
    local function bind(inst, prop, spec)
        inst[prop] = resolve(spec)
        table.insert(themed, { inst, prop, spec })
        return inst
    end
    local function refreshTheme()
        for i = #themed, 1, -1 do
            local e = themed[i]
            if e[1].Parent == nil then
                table.remove(themed, i)
            else
                e[1][e[2]] = resolve(e[3])
            end
        end
        for i = #lookers, 1, -1 do
            local l = lookers[i]
            if l.row.Parent == nil then
                table.remove(lookers, i)
            else
                l.fn(false)
            end
        end
    end

    local function applyFont(inst, size, bold)
        local preset = FontPresets[FontFamily] or FontPresets.Gotham
        inst.Font = bold and preset.Bold or preset.Regular
        inst.TextSize = math.floor(size * FontScale + 0.5)
    end
    local function bindFont(inst, size, bold)
        applyFont(inst, size, bold)
    end

    local backdropGlass = false
    local function glassOpacity(inst)
        if backdropGlass and inst.Name ~= "MainFrame" then return math.max(GTrans, 0.28) end
        return GTrans
    end
    local function bindGlass(inst)
        inst.BackgroundTransparency = glassOpacity(inst)
        table.insert(glass, inst)
    end
    local function setGlass(t)
        GTrans = math.clamp(t, 0, 0.9)
        for i = #glass, 1, -1 do
            if glass[i].Parent == nil then
                table.remove(glass, i)
            else
                glass[i].BackgroundTransparency = glassOpacity(glass[i])
            end
        end
    end

    local function inputColor(t)
        return t.Input
    end
    local function listColor(t)
        return t.Row:Lerp(t.Paper, 0.5)
    end
    local function dimInk(t)
        return t.Ink:Lerp(t.Paper, 0.45)
    end

    local gui = ownedGui
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.DisplayOrder = Config.DisplayOrder or 999

local camera = workspace.CurrentCamera
local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
local startSize = savedSize or UDim2.fromOffset(math.min(580, math.floor(vp.X * 0.94)), math.min(330, math.floor(vp.Y * 0.8)))
local startPos = savedPos or UDim2.new(0.5, -startSize.X.Offset / 2, 0.5, -startSize.Y.Offset / 2)

local blackout = new("Frame", {
    Name = "NierBlackout", Size = UDim2.fromScale(1,1), Position = UDim2.fromScale(0,0),
    BackgroundColor3 = Color3.new(0,0,0), BorderSizePixel = 0, Visible = false, ZIndex = 1,
}, gui)
local main = new("Frame", {
    Name = "MainFrame",
    Size = startSize,
    Position = startPos,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Visible = false,
}, gui)
mainUIScale = new("UIScale", { Scale = OverallScalePercent / 100 }, main)
bind(main, "BackgroundColor3", "Paper")
bindGlass(main)
local mainStroke = new("UIStroke", { Thickness = 1, Enabled = BorderEnabled }, main)
bind(mainStroke, "Color", "Line")

local bgImageLabel = new("ImageLabel", {
    Name = "CustomBackgroundImage",
    BackgroundTransparency = 1,
    Size = UDim2.fromScale(1, 1),
    ZIndex = 0,
    Image = BgImage,
    ImageTransparency = BgImageTransparency,
    ScaleType = Enum.ScaleType.Crop,
    Visible = BgImageEnabled and BgImage ~= "",
}, main)
local carBackdrop = new("Frame", {
    Name = "CarBackdrop", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
    BorderSizePixel = 0, ZIndex = 0, Active = false, ClipsDescendants = true,
}, main)
local function UpdateBackgroundImage(id)
    BgImage = id or ""
    bgImageLabel.Image = BgImage
    bgImageLabel.Visible = BgImageEnabled and BgImage ~= ""
end
local function UpdateBackgroundImageTransparency(t)
    BgImageTransparency = t
    bgImageLabel.ImageTransparency = t
end
local function UpdateBackgroundImageEnabled(state)
    BgImageEnabled = state
    bgImageLabel.Visible = BgImageEnabled and BgImage ~= ""
end

local function persistTheme()
    local colors = {}
    for token, col in pairs(Theme) do
        colors[token] = arr(col)
    end
    ThemeSettings.Colors = colors
    ThemeSettings.PresetName = CurrentPreset
    ThemeSettings.PageAnimation = PageAnimation
    ThemeSettings.OpenCloseAnimation = OpenCloseAnimation
    ThemeSettings.NotifyAnimation = NotifyAnimation
    ThemeSettings.NotifyPosition = NotifyPosition
    ThemeSettings.IslandEnabled = IslandEnabled
    ThemeSettings.IslandAnimation = IslandAnimation
    ThemeSettings.IslandOptions = table.clone(IslandOptions)
    ThemeSettings.CarIntroEnabled = carSetting
    ThemeSettings.CarBackdropStrength = CarBackdropStrength
    ThemeSettings.SoundEnabled = Library.SoundEnabled
    ThemeSettings.AutoSave = AS.enabled
    ThemeSettings.Transparency = GTrans
    ThemeSettings.FontFamily = FontFamily
    ThemeSettings.FontScale = FontScale
    ThemeSettings.Language = Language
    ThemeSettings.StripAnimation = StripAnim
    ThemeSettings.BorderEnabled = BorderEnabled
    ThemeSettings.BackgroundImage = BgImage
    ThemeSettings.BackgroundImageTransparency = BgImageTransparency
    ThemeSettings.BackgroundImageEnabled = BgImageEnabled
    ThemeSettings.MobileStyle = MobileStyle
    ThemeSettings.ToggleKey = toggleKey and toggleKey.Name or nil
    ThemeSettings.OverallScalePercent = OverallScalePercent
    ThemeSettings.ToggleButtonScalePercent = ToggleButtonScalePercent
    ThemeSettings.SoundVolume = Library.SoundVolume
end
persistTheme()
AS.markDirty = function() SaveConfig(main) end
AS.flushNow = function() end
AS.saveChange = function(syncCarChoice) return SaveConfig(main, false, syncCarChoice) end
local function save(mode, syncCarChoice)
    persistTheme()
    if mode == "immediate" then return AS.saveChange(syncCarChoice) end
    AS.markDirty(mode == "intro")
end

connect(game:GetService("ReplicatedStorage").ChildAdded, function(child)
    if child.Name == CarPreference.Name then CarPreference.flush() end
end)

local function makeDraggable(handle, target, onEnd, scaleProvider)
    target = target or handle
    local dragging, dragStart, startP, moved = false, nil, nil, false
    connect(handle.InputBegan, function(input)
        if isPointer(input) then
            dragging, moved = true, false
            dragStart, startP = input.Position, target.Position
            local c
            c = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    c:Disconnect()
                    if onEnd and moved then
                        onEnd()
                    end
                end
            end)
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if dragging and isMove(input) then
            local d = input.Position - dragStart
            if d.Magnitude > 4 then
                moved = true
            end
            local scaleFactor = scaleProvider and scaleProvider() or 1
            scaleFactor = math.max(tonumber(scaleFactor) or 1, 0.01)
            local dx, dy = d.X / scaleFactor, d.Y / scaleFactor
            target.Position = UDim2.new(startP.X.Scale, startP.X.Offset + dx, startP.Y.Scale, startP.Y.Offset + dy)
        end
    end)
    return function()
        return moved
    end
end

local function makeDrag(obj, update, onEnd)
    local dragging = false
    connect(obj.InputBegan, function(input)
        if isPointer(input) then
            dragging = true
            update(input)
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if dragging and isMove(input) then
            update(input)
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if dragging and isPointer(input) then
            dragging = false
            if onEnd then
                onEnd()
            end
        end
    end)
end

local TITLE_H = 22
local STRIP_H = 9
local SIDE_W = 0.29
local BODY_TOP = TITLE_H + STRIP_H

local top = new("Frame", { Name = "TopBar", Size = UDim2.new(1, 0, 0, TITLE_H), BorderSizePixel = 0, ZIndex = 3 }, main)
bind(top, "BackgroundColor3", function(t)
    return t.Accent:Lerp(t.Cream, 0.07)
end)

local titleX = 24
if Config.Logo and Config.Logo ~= "" then
    local logoImg = new("ImageLabel", {
        Name = "Logo",
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 5, 0.5, -8),
        Size = UDim2.fromOffset(16, 16),
        Image = "",
        ScaleType = Enum.ScaleType.Fit,
        ZIndex = 4,
    }, top)
    task.spawn(function()
        local asset = resolveLogo(Config.Logo)
        if asset and logoImg.Parent then
            logoImg.Image = asset
        end
    end)
titleX = 27
else
    local dia = new("Frame", {
        Position = UDim2.new(0, 8, 0.5, -4),
        Size = UDim2.fromOffset(8, 8),
        Rotation = 45,
        BorderSizePixel = 0,
        ZIndex = 4,
    }, top)
bind(dia, "BackgroundColor3", "Cream")
end

local titleLabel = new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0, titleX, 0, 0),
    Size = UDim2.new(1, -titleX - 30, 1, 0),
    Text = WindowName,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    ZIndex = 4,
}, top)
bindFont(titleLabel, 12, true)
bind(titleLabel, "TextColor3", "Cream")

local gearBtn = new("ImageButton", {
    Name = "SettingsGearBtn",
    BackgroundTransparency = 1,
    Position = UDim2.new(1, -21, 0.5, -7),
    Size = UDim2.fromOffset(14, 14),
    Image = Icons["lucide-settings"] or "",
    ImageTransparency = 0.45,
    ZIndex = 5,
}, top)
bind(gearBtn, "ImageColor3", "Cream")
gearBtn.MouseEnter:Connect(function()
    tw(gearBtn, 0.12, { ImageTransparency = 0 })
end)
gearBtn.MouseLeave:Connect(function()
    tw(gearBtn, 0.12, { ImageTransparency = 0.45 })
end)

local function hline(parent, pos, size)
    local f = new("Frame", { Position = pos, Size = size, BorderSizePixel = 0, ZIndex = 2 }, parent)
    bind(f, "BackgroundColor3", "Line")
    return f
end

local function dotStrip(yPos)
    local strip = new("Frame", {
        Name = "DotStrip",
        BackgroundTransparency = 1,
        Position = yPos,
        Size = UDim2.new(1, 0, 0, STRIP_H),
        ClipsDescendants = true,
        ZIndex = 2,
    }, main)
local ln = new("Frame", { Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0, BackgroundTransparency = 0.35 }, strip)
bind(ln, "BackgroundColor3", "Line")
local CELL = 22
for i = 0, math.ceil(900 / CELL) do
    local cx = i * CELL + 11
    for _, d in ipairs({ { -3, 3 }, { 3, 3 }, { 0, 6 } }) do
        local dot = new("Frame", {
            Position = UDim2.fromOffset(cx + d[1], d[2]),
            Size = UDim2.fromOffset(1, 1),
            BorderSizePixel = 0,
            BackgroundTransparency = 0.45,
        }, strip)
    bind(dot, "BackgroundColor3", "Ink")
end
end
return strip
end
dotStrip(UDim2.fromOffset(0, TITLE_H))
dotStrip(UDim2.new(0, 0, 1, -STRIP_H))

local decor = new("Frame", {
    Name = "Decor",
    BackgroundTransparency = 1,
    Size = UDim2.fromScale(1, 1),
    ClipsDescendants = true,
    ZIndex = 0,
}, main)
local function decoLine(pos, length, rot)
    local f = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = pos,
        Size = UDim2.fromOffset(length, 1),
        Rotation = rot,
        BorderSizePixel = 0,
        BackgroundTransparency = 0.8,
        ZIndex = 0,
    }, decor)
bind(f, "BackgroundColor3", "Line")
end
local function decoArc(pos, diameter)
    local c = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = pos,
        Size = UDim2.fromOffset(diameter, diameter),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 0,
    }, decor)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, c)
local s = new("UIStroke", { Thickness = 1, Transparency = 0.7 }, c)
bind(s, "Color", "Line")
end
decoLine(UDim2.new(0.26, 0, 0.43, 0), 320, 60)
decoLine(UDim2.new(0.26, 14, 0.43, 0), 320, 60)
decoLine(UDim2.new(0.73, 0, 0.64, 0), 270, 42)
decoLine(UDim2.new(0.8, 20, 0.7, 0), 200, 40)
decoArc(UDim2.new(1, 0, 1, -4), 200)
decoArc(UDim2.new(1, 0, 1, -4), 218)

local body = new("Frame", {
    Name = "Body",
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(0, BODY_TOP),
    Size = UDim2.new(1, 0, 1, -(BODY_TOP + STRIP_H)),
}, main)

local Sidebar = new("ScrollingFrame", {
    Name = "Sidebar",
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Size = UDim2.new(SIDE_W, 0, 1, 0),
    ScrollBarThickness = 0,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, body)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 13) }, Sidebar)
new("UIPadding", { PaddingTop = UDim.new(0, 20), PaddingBottom = UDim.new(0, 10) }, Sidebar)

local divider = new("Frame", {
    Name = "Divider",
    Position = UDim2.new(SIDE_W, 0, 0, 0),
    Size = UDim2.new(0, 9, 1, 0),
    BorderSizePixel = 0,
    BackgroundTransparency = 0.55,
    ZIndex = 2,
}, body)
bind(divider, "BackgroundColor3", "Line")
hline(divider, UDim2.fromOffset(0, 0), UDim2.new(0, 1, 1, 0))
hline(divider, UDim2.fromOffset(8, 0), UDim2.new(0, 1, 1, 0))

local ContentContainer = new("Frame", {
    Name = "ContentContainer",
    BackgroundTransparency = 1,
    ClipsDescendants = true,
    Position = UDim2.new(SIDE_W, 9, 0, 0),
    Size = UDim2.new(1 - SIDE_W, -9, 1, 0),
}, body)

local rail = new("Frame", {
    Name = "Rail",
    BackgroundTransparency = 1,
    Position = UDim2.new(1, -15, 0, 14),
    Size = UDim2.new(0, 9, 1, -22),
    ZIndex = 5,
}, ContentContainer)
local railStroke = new("UIStroke", { Thickness = 1 }, rail)
bind(railStroke, "Color", "Line")

makeDraggable(top, main, function()
    save()
end, function()
return OverallScalePercent / 100
end)

local resizeBtn = new("TextButton", {
    Name = "ResizeBtn",
    BackgroundTransparency = 1,
    Position = UDim2.new(1, -15, 1, -15),
    Size = UDim2.fromOffset(15, 15),
    Text = "◢",
    TextTransparency = 0.55,
    ZIndex = 10,
}, main)
bindFont(resizeBtn, 11, true)
bind(resizeBtn, "TextColor3", "Accent")
do
    local resizing, resizeStart, startAbs = false, nil, nil
    connect(resizeBtn.InputBegan, function(input)
        if isPointer(input) then
            resizing = true
            resizeStart = input.Position
            startAbs = Vector2.new(main.Size.X.Offset, main.Size.Y.Offset)
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if resizing and isMove(input) then
            local d = input.Position - resizeStart
            local scaleFactor = math.max(OverallScalePercent / 100, 0.01)
            main.Size = UDim2.fromOffset(
            math.clamp(startAbs.X + d.X / scaleFactor, 360, 900),
            math.clamp(startAbs.Y + d.Y / scaleFactor, 240, 650)
            )
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if resizing and isPointer(input) then
            resizing = false
            save()
        end
    end)
end

local stripHost = new("Frame", {
    Name = "Strips",
    BackgroundTransparency = 1,
    ClipsDescendants = true,
    Visible = false,
    ZIndex = 60,
}, gui)
stripUIScale = new("UIScale", { Scale = OverallScalePercent / 100 }, stripHost)
local rng = Random.new()
local animating = false
local pendingThemeAction = nil
local runThemeTransition

local StripVariants = {
    Classic = { n = 9, angle = -13, barW = 0.22 },
    Shutter = { n = 12, angle = 0, barW = 0.2, fixedR = 0.5, step = 0.018, dynamicPad = true },
    Slash = { n = 7, angle = 24, barW = 0.3, dynamicPad = true },
    Pinstripe = { n = 16, angle = 0, barW = 0.095, step = 0.012, dynamicPad = true },
    ["Reverse Slash"] = { n = 8, angle = -27, barW = 0.27, dynamicPad = true },
    Crosscut = { n = 22, angle = 35, alternateAngle = -35, barW = 1.08, step = 0.010, dynamicPad = true },
}

local function flushPendingThemeAction()
    local action = pendingThemeAction
    pendingThemeAction = nil
    if action then
        task.defer(function()
            if runThemeTransition then
                runThemeTransition(action)
            end
        end)
    end
end

local function buildStrips(W, H, collapsed, variant)
    variant = variant or StripVariants.Classic
    local n = variant.n

    for _, child in ipairs(stripHost:GetChildren()) do
        if child ~= stripUIScale then
            child:Destroy()
        end
    end

    local x0, x1
    if variant.dynamicPad then
        local maxAngle = math.max(math.abs(variant.angle or 0), math.abs(variant.alternateAngle or 0))
        local angleRad = math.rad(maxAngle)
        local pad = 0.9 * H * math.abs(math.sin(angleRad))
            + 0.5 * W * (variant.barW or 0) * math.abs(math.cos(angleRad))
            + 0.16 * W
        x0, x1 = -pad, W + pad
    else
        x0, x1 = -0.08 * W, 1.12 * W
    end

    local spacing = (x1 - x0) / math.max(n - 1, 1)
    local barWidth = W * variant.barW
    if not variant.alternateAngle then
        barWidth = math.max(barWidth, spacing * math.cos(math.rad(variant.angle or 0)) * 1.45)
    end
    local stepDelay = variant.step and math.min(variant.step, 0.22 / math.max(n - 1, 1)) or nil

    local list = {}
    for i = 1, n do
        local r
        if variant.fixedR then
            r = variant.fixedR
        elseif variant.rByIndex then
            r = 0.1 + 0.8 * ((i - 1) / math.max(n - 1, 1))
        else
            r = rng:NextNumber(0.1, 0.9)
        end
        local xc = x0 + (i - 1) * ((x1 - x0) / math.max(n - 1, 1))
        local stripAngle = variant.alternateAngle and (i % 2 == 0 and variant.alternateAngle or variant.angle) or variant.angle

        local band = new("Frame", {
            BackgroundTransparency = 1,
            ClipsDescendants = true,
            ZIndex = 60,
            Position = collapsed and UDim2.fromOffset(0, r * H) or UDim2.fromOffset(0, 0),
            Size = collapsed and UDim2.fromOffset(W, 0) or UDim2.fromOffset(W, H),
        }, stripHost)
    local bar = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        BorderSizePixel = 0,
        ZIndex = 60,
        Position = UDim2.fromOffset(xc, H / 2 - (collapsed and r * H or 0)),
        Size = UDim2.fromOffset(barWidth, H * 1.8),
        Rotation = stripAngle,
        BackgroundColor3 = Theme.Paper,
        BackgroundTransparency = collapsed and 0 or 1,
    }, band)
local stroke = new("UIStroke", {
    Thickness = 1,
    Color = Theme.Line,
    Transparency = collapsed and 0.4 or 1,
}, bar)
local delay = stepDelay and ((i - 1) * stepDelay) or rng:NextNumber(0, 0.22)
list[i] = { band = band, bar = bar, stroke = stroke, r = r, xc = xc, delay = delay }
end
return list
end

local function playStrips(opening, variant)
    local W, H = main.Size.X.Offset, main.Size.Y.Offset
    stripHost.Position = main.Position
    stripHost.Size = main.Size
    local list = buildStrips(W, H, opening, variant)
    stripHost.Visible = true

    local grow = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
    local fade = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local quick = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local maxDelay = 0
    for _, s in ipairs(list) do
        maxDelay = math.max(maxDelay, s.delay)
    end
    local fadeSpread = 0.315
    local coverSpread = 0.27
    local fadeStep = fadeSpread / math.max(#list, 1)
    local coverStep = coverSpread / math.max(#list, 1)

    local strokeT = mainStroke.Transparency

    local function finish()
        stripHost.Visible = false
        mainStroke.Transparency = strokeT
        for _, child in ipairs(stripHost:GetChildren()) do
            if child ~= stripUIScale then
                child:Destroy()
            end
        end
        animating = false
        flushPendingThemeAction()
    end

    if opening then
        mainStroke.Transparency = 1

        for _, s in ipairs(list) do
            task.delay(s.delay, function()
                TweenService:Create(s.band, grow, { Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(W, H) }):Play()
                TweenService:Create(s.bar, grow, { Position = UDim2.fromOffset(s.xc, H / 2) }):Play()
            end)
        end

        task.delay(maxDelay + 0.33, function()
            main.Visible = true
            TweenService:Create(mainStroke, fade, { Transparency = strokeT }):Play()
            for i, s in ipairs(list) do
                task.delay((i - 1) * fadeStep, function()
                    TweenService:Create(s.bar, fade, { BackgroundTransparency = 1 }):Play()
                    TweenService:Create(s.stroke, fade, { Transparency = 1 }):Play()
                end)
            end
            task.delay(fadeSpread + 0.36, finish)
        end)
    else
        local backing = new("Frame", {
            Name = "CloseCover",
            Size = UDim2.fromOffset(W, H),
            BackgroundColor3 = Theme.Paper,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ZIndex = 59,
        }, stripHost)
        TweenService:Create(mainStroke, TweenInfo.new(coverSpread + 0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
        task.delay(coverSpread * 0.8, function()
            if backing.Parent then
                TweenService:Create(backing, quick, { BackgroundTransparency = 0 }):Play()
            end
        end)

        for i, s in ipairs(list) do
            task.delay((#list - i) * coverStep, function()
                TweenService:Create(s.bar, quick, { BackgroundTransparency = 0 }):Play()
                TweenService:Create(s.stroke, quick, { Transparency = 0.4 }):Play()
            end)
        end

        task.delay(coverSpread + 0.3, function()
            main.Visible = false
            mainStroke.Transparency = strokeT
            if backing.Parent then
                TweenService:Create(backing, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
            end
            for _, s in ipairs(list) do
                task.delay(s.delay, function()
                    TweenService:Create(s.band, grow, { Position = UDim2.fromOffset(0, s.r * H), Size = UDim2.fromOffset(W, 0) }):Play()
                    TweenService:Create(s.bar, grow, { Position = UDim2.fromOffset(s.xc, H / 2 - s.r * H) }):Play()
                end)
            end
            task.delay(maxDelay + 0.34, finish)
        end)
    end
end

local function offsetUDim2(position, dx, dy)
    return UDim2.new(position.X.Scale, position.X.Offset + dx, position.Y.Scale, position.Y.Offset + dy)
end

local function scaleUDim2(size, factor)
    return UDim2.new(size.X.Scale * factor, size.X.Offset * factor, size.Y.Scale * factor, size.Y.Offset * factor)
end

local function collectTransparencyTargets(root)
    local targets = {}
    local objects = { root }
    for _, descendant in ipairs(root:GetDescendants()) do
        table.insert(objects, descendant)
    end
    for _, object in ipairs(objects) do
        local props = {}
        if object:IsA("GuiObject") then
            props.BackgroundTransparency = object.BackgroundTransparency
        end
        if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
            props.TextTransparency = object.TextTransparency
            props.TextStrokeTransparency = object.TextStrokeTransparency
        end
        if object:IsA("ImageLabel") or object:IsA("ImageButton") then
            props.ImageTransparency = object.ImageTransparency
        end
        if object:IsA("ScrollingFrame") then
            props.ScrollBarImageTransparency = object.ScrollBarImageTransparency
        end
        if object:IsA("UIStroke") then
            props.Transparency = object.Transparency
        end
        for property, value in pairs(props) do
            if type(value) == "number" and value < 0.999 then
                table.insert(targets, { instance = object, property = property, value = value })
            end
        end
    end
    table.sort(targets, function(a, b)
        local ay = a.instance:IsA("GuiObject") and a.instance.AbsolutePosition.Y or 0
        local by = b.instance:IsA("GuiObject") and b.instance.AbsolutePosition.Y or 0
        return ay < by
    end)
    return targets
end

local function restoreTransparencyTargets(targets)
    for _, target in ipairs(targets) do
        if target.instance and target.instance.Parent then
            pcall(function() target.instance[target.property] = target.value end)
        end
    end
end

local function playWindowStyle(shouldOpen, style)
    if style == "None" then
        main.Visible = shouldOpen
        return
    end

    animating = true
    local basePosition = main.Position
    local baseSize = main.Size
    local width = math.max(main.AbsoluteSize.X, baseSize.X.Offset, 1)
    local height = math.max(main.AbsoluteSize.Y, baseSize.Y.Offset, 1)
    local duration = (style == "Glitch" and 0.34) or (style == "Pop" and 0.38) or 0.30
    local motionPosition = basePosition
    local motionSize = baseSize

    if style == "Slide Left" then
        motionPosition = offsetUDim2(basePosition, -width * 0.88, 0)
    elseif style == "Slide Right" then
        motionPosition = offsetUDim2(basePosition, width * 0.88, 0)
    elseif style == "Slide Up" then
        motionPosition = offsetUDim2(basePosition, 0, -height * 0.88)
    elseif style == "Slide Down" then
        motionPosition = offsetUDim2(basePosition, 0, height * 0.88)
    elseif style == "Glitch" then
        motionPosition = offsetUDim2(basePosition, -18, 3)
    elseif style == "Zoom" or style == "Pop" then
        local factor = style == "Pop" and 0.78 or 0.88
        motionSize = scaleUDim2(baseSize, factor)
        motionPosition = offsetUDim2(basePosition, width * (1 - factor) / 2, height * (1 - factor) / 2)
    end

    local transparencyTargets = collectTransparencyTargets(main)
    if shouldOpen then
        main.Visible = true
        main.Position = (style == "Fade") and basePosition or motionPosition
        main.Size = (style == "Zoom" or style == "Pop") and motionSize or baseSize
        for _, target in ipairs(transparencyTargets) do
            if target.instance and target.instance.Parent then
                pcall(function() target.instance[target.property] = 1 end)
            end
        end

        local easingStyle = style == "Pop" and Enum.EasingStyle.Back or (style == "Zoom" and Enum.EasingStyle.Quint or Enum.EasingStyle.Quart)
        local info = TweenInfo.new(duration, easingStyle, Enum.EasingDirection.Out)
        local motion = TweenService:Create(main, info, { Position = basePosition, Size = baseSize })
        motion:Play()
        for index, target in ipairs(transparencyTargets) do
            if target.instance and target.instance.Parent then
                local fadeInfo = TweenInfo.new(style == "Glitch" and 0.18 or duration * 0.86, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
                local tween = TweenService:Create(target.instance, fadeInfo, { [target.property] = target.value })
                if style == "Glitch" then
                    task.delay((index - 1) % 4 * 0.018, function()
                        if animating and target.instance and target.instance.Parent then tween:Play() end
                    end)
                else
                    tween:Play()
                end
            end
        end
        if style == "Glitch" then
            task.delay(0.05, function()
                if animating and main.Parent then
                    TweenService:Create(main, TweenInfo.new(0.07, Enum.EasingStyle.Linear), { Position = offsetUDim2(basePosition, 10, -2) }):Play()
                end
            end)
            task.delay(0.13, function()
                if animating and main.Parent then
                    TweenService:Create(main, TweenInfo.new(0.09, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = basePosition }):Play()
                end
            end)
        end
        task.delay(duration + 0.08, function()
            if main.Parent then
                main.Position = basePosition
                main.Size = baseSize
            end
            animating = false
            flushPendingThemeAction()
        end)
    else
        local outPosition = (style == "Fade") and basePosition or motionPosition
        local outSize = (style == "Zoom" or style == "Pop") and motionSize or baseSize
        local easingStyle = style == "Pop" and Enum.EasingStyle.Back or Enum.EasingStyle.Quad
        local info = TweenInfo.new(duration * 0.82, easingStyle, Enum.EasingDirection.In)
        local motion = TweenService:Create(main, info, { Position = outPosition, Size = outSize })
        motion:Play()
        for _, target in ipairs(transparencyTargets) do
            if target.instance and target.instance.Parent then
                TweenService:Create(target.instance, TweenInfo.new(duration * 0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { [target.property] = 1 }):Play()
            end
        end
        if style == "Glitch" then
            task.delay(0.08, function()
                if animating and main.Parent then
                    TweenService:Create(main, TweenInfo.new(0.06, Enum.EasingStyle.Linear), { Position = offsetUDim2(basePosition, 12, -2) }):Play()
                end
            end)
        end
        task.delay(duration + 0.02, function()
            if main.Parent then
                main.Visible = false
                main.Position = basePosition
                main.Size = baseSize
                restoreTransparencyTargets(transparencyTargets)
            end
            animating = false
            flushPendingThemeAction()
        end)
    end
end

local CarIntro = {
    busy = false,
    startupPending = Config.StartOpen ~= false or CarPolicy.prompt,
    choiceGate = CarPolicy.prompt and type(carSetting) ~= "boolean",
}

function CarIntro.mount()
    if CarIntro.frame then return true end
    if not CarIntroEnabled then return false end
    local template = Config.CarIntroModel
    if typeof(template) ~= "Instance" then
        local name = type(template) == "string" and template or "NierCar"
        template = game:GetService("ReplicatedStorage"):FindFirstChild(name)
    end
    if not template or not template:IsA("Model") then
        EmbeddedCar.start()
        template = EmbeddedCar.model
    end
    if not template then return false end
    local model = Instance.new("Model")
    model.Name = "PreviewOnly"
    local body, leds, parts = {}, {}, {}
    for _, source in ipairs(template:GetDescendants()) do
        if source:IsA("MeshPart") then
            local child = source:Clone()
            if child then
                for _, item in ipairs(child:GetDescendants()) do
                    if item.Parent and not (item:IsA("SurfaceAppearance") and item.Parent == child) then item:Destroy() end
                end
                child.Anchored, child.CanCollide, child.CanTouch, child.CanQuery = true, false, false, false
                child.CastShadow = false
                child.Parent = model
                table.insert(parts, child)
                if child.Name:upper():find("LED", 1, true) then
                    child.Material = Enum.Material.Neon
                    child.Color = Color3.new(1, 1, 1)
                    table.insert(leds, child)
                else
                    table.insert(body, child)
                end
            end
        end
    end
    if #parts == 0 or #parts > 16 then model:Destroy(); return false end
    local _, size = model:GetBoundingBox()
    local extent = math.max(size.X, size.Y, size.Z)
    if extent < 0.01 then model:Destroy(); return false end
    model:ScaleTo(model:GetScale() * 7.4 / extent)
    local bounds = model:GetBoundingBox()
    local base = CFrame.new(-bounds.Position) * model:GetPivot()
    local frame = new("ViewportFrame", {
        Name = "NierCarViewport", BackgroundTransparency = 1, Active = false, Visible = false,
        AnchorPoint = Vector2.new(0.5, 0.5), ImageTransparency = 1, ZIndex = 70,
        Ambient = Color3.fromRGB(82, 95, 122), LightColor = Color3.fromRGB(214, 229, 247),
        LightDirection = Vector3.new(-1, -1.3, 1),
    }, gui)
    model.Parent = frame
    local cam = new("Camera", { FieldOfView = 32 }, frame)
    cam.CFrame = CFrame.lookAt(Vector3.new(0, 1.85, -13.5), Vector3.new(0, -0.05, 0))
    frame.CurrentCamera = cam
    CarIntro.frame, CarIntro.model, CarIntro.base, CarIntro.camera = frame, model, base, cam
    CarIntro.parts, CarIntro.body, CarIntro.leds = parts, body, leds
    task.defer(function()
        if frame.Parent then
            pcall(function() game:GetService("ContentProvider"):PreloadAsync(parts) end)
        end
    end)
    return true
end

function CarIntro.stopFrameLoop()
    if CarIntro.conn then CarIntro.conn:Disconnect(); CarIntro.conn = nil end
end

function CarIntro.hide()
    CarIntro.stopFrameLoop()
    CarIntro.mode, CarIntro.busy = nil, false
    CarIntro.changeMenu = nil
    if CarIntro.frame then CarIntro.frame.Visible = false end
    if backdropGlass then
        backdropGlass = false
        setGlass(GTrans)
    end
end

local function easeCar(t)
    t = math.clamp(t, 0, 1)
    return t * t * t * (t * (t * 6 - 15) + 10)
end

local function carPhase(t, first, last)
    return easeCar((t - first) / (last - first))
end

local function lerpCar(a, b, t)
    return a + (b - a) * t
end

local function parkFov(width, height)
    local aspect = math.max(0.40, width / math.max(1, height))
    return math.clamp(math.deg(2 * math.atan(7.5 / (2 * 13.5 * aspect * 0.86))), 16, 58)
end

function CarIntro.setPose(yaw, travel)
    local C = CarIntro
    if travel == C.travel and yaw == C.lastYaw then return end
    local front = fit(Config.CarFrontYaw, 0, -360, 360)
    C.model:PivotTo(CFrame.new(0, 0, travel) * CFrame.Angles(0, yaw + math.rad(front), 0) * C.base)
    C.travel, C.lastYaw = travel, yaw
end

function CarIntro.setFade(bodyFade, ledFade)
    local C = CarIntro
    local bf, lf = math.floor(bodyFade * 50 + 0.5) / 50, math.floor(ledFade * 50 + 0.5) / 50
    if C.bodyFade ~= bf then
        C.bodyFade = bf
        for _, part in ipairs(C.body) do part.LocalTransparencyModifier = bf end
    end
    if C.ledFade ~= lf then
        C.ledFade = lf
        for _, part in ipairs(C.leds) do part.LocalTransparencyModifier = lf end
    end
end

function CarIntro.park()
    local C = CarIntro
    local frame = C.frame
    frame.Visible = false
    frame.Parent = carBackdrop
    frame.ZIndex = 0
    frame.Position = UDim2.fromScale(0.5, 0.5)
    frame.Size = UDim2.fromScale(1, 1)
    frame.ImageTransparency = 1 - CarBackdropStrength
    C.camera.FieldOfView = parkFov(main.AbsoluteSize.X, main.AbsoluteSize.Y)
    C.setFade(0, 0)
    C.setPose(math.rad(81), 0)
    C.viewIndex = 0
    C.px, C.py, C.sw, C.sh = nil, nil, nil, nil
    frame.Visible = true
    C.mode, C.busy = "parked", false
    backdropGlass = true
    setGlass(GTrans)
    C.stopFrameLoop()
end

connect(main:GetPropertyChangedSignal("AbsoluteSize"), function()
    if CarIntro.frame and CarIntro.mode == "parked" then
        CarIntro.camera.FieldOfView = parkFov(main.AbsoluteSize.X, main.AbsoluteSize.Y)
    end
end)

local CarViewAngles = { math.rad(47), math.rad(81), math.rad(125), math.rad(81) }

function CarIntro.onTabChanged()
    local C = CarIntro
    if Config.CarTabMotion == false or not CarIntroEnabled or not main.Visible or C.mode ~= "parked"
        or not C.frame or not C.frame.Visible or not C.model then return end
    C.viewIndex = (C.viewIndex or 0) % #CarViewAngles + 1
    local yawTo = CarViewAngles[C.viewIndex]
    local yaw0 = C.lastYaw or math.rad(81)
    local elapsed, tick = 0, 0
    local duration = math.clamp(0.33 + math.abs(yawTo - yaw0) * 0.50, 0.45, 0.85)
    local interval = 1 / (isMobile and 30 or 60)
    C.stopFrameLoop()
    C.conn = game:GetService("RunService").RenderStepped:Connect(function(dt)
        if not gui.Parent or not main.Visible or not C.frame or C.mode ~= "parked" then
            C.stopFrameLoop()
            return
        end
        elapsed += dt
        tick += dt
        if tick + 0.0001 >= interval or elapsed >= duration then
            tick = math.max(0, tick % interval)
            C.setPose(lerpCar(yaw0, yawTo, easeCar(elapsed / duration)), 0)
        end
        if elapsed >= duration then C.stopFrameLoop() end
    end)
end

function CarIntro.draw(mode, elapsed)
    local C = CarIntro
    local frame = C.frame
    local size = gui.AbsoluteSize
    local vw = math.max(1, size.X)
    local vh = math.max(1, size.Y)
    local w0, h0 = math.max(1, main.AbsoluteSize.X), math.max(1, main.AbsoluteSize.Y)
    local guiPos = gui.AbsolutePosition
    local dx = main.AbsolutePosition.X - guiPos.X + w0 * 0.5
    local dy = main.AbsolutePosition.Y - guiPos.Y + h0 * 0.5
    if mode == "close" then
        dx, dy, w0, h0 = C.exitX, C.exitY, C.exitW, C.exitH
    end
    local heroW = math.min(650, vw * 0.90, vh * 1.04)
    local heroH = heroW * 0.62
    local opening = mode == "open"
    local total = opening and 1.44 or 1.02
    local raw = math.clamp(elapsed / total, 0, 1)
    local t = opening and raw or 1 - raw
    local move = carPhase(t, 0.09, 0.75)
    local dock = carPhase(t, 0.50, 1)
    local turn = carPhase(t, 0.36, 1)
    local body = carPhase(t, #C.leds > 0 and 0.14 or 0.03, 0.56)
    local leds = carPhase(t, 0.018, 0.23)
    local scale = lerpCar(0.77, 1.03, move)
    local x = lerpCar(vw * 0.5, dx, dock)
    local y = lerpCar(vh * lerpCar(0.65, 0.48, move), dy, dock)
    local w = lerpCar(heroW * scale, w0, dock)
    local h = lerpCar(heroH * scale, h0, dock)
    local opacity = carPhase(t, 0, 0.18) * lerpCar(1, CarBackdropStrength, dock)
    C.setFade(1 - body, 1 - leds)
    frame.Position = UDim2.fromOffset(x, y)
    frame.Size = UDim2.fromOffset(w, h)
    frame.ImageTransparency = 1 - opacity
    C.camera.FieldOfView = lerpCar(32, parkFov(w0, h0), dock)
    local yawTarget = opening and math.rad(81) or (C.exitYaw or math.rad(81))
    C.setPose(yawTarget * turn, lerpCar(3.9, 0, move))
    if opening then
        if C.changeMenu and t >= 0.79 then
            local reveal = C.changeMenu
            C.changeMenu = nil
            reveal()
        end
        if raw >= 1 and ((main.Visible and not animating) or elapsed > total + 0.5) then C.park() end
    elseif raw >= 1 then
        C.hide()
    end
end

function CarIntro.start(open, changeMenu)
    if not CarIntroEnabled then return false end
    local ok, mounted = pcall(CarIntro.mount)
    if not ok or not mounted then return false end
    local C = CarIntro
    C.busy, C.mode, C.clock = true, open and "open" or "close", 0
    C.changeMenu = open and changeMenu or nil
    if not open then
        local pos, size, origin = main.AbsolutePosition, main.AbsoluteSize, gui.AbsolutePosition
        C.exitW, C.exitH = math.max(1, size.X), math.max(1, size.Y)
        C.exitX, C.exitY = pos.X - origin.X + C.exitW / 2, pos.Y - origin.Y + C.exitH / 2
        C.exitYaw = C.lastYaw
        backdropGlass = false
        setGlass(GTrans)
    end
    C.frame.Visible = false
    C.frame.Parent = gui
    C.frame.ZIndex = 70
    C.stopFrameLoop()
    local function safelyDraw()
        local success, err = pcall(C.draw, C.mode, C.clock)
        if not success then
            local fallback = C.changeMenu
            C.hide()
            if fallback then fallback() end
            if not C.warned then warn("[NierLibrary] Car intro unavailable: " .. tostring(err)); C.warned = true end
        end
        return success
    end
    if not safelyDraw() then
        if not open then changeMenu() end
        return true
    end
    C.frame.Visible = true
    if not open then changeMenu() end
    local elapsedStep, interval = 0, 1 / (isMobile and 30 or 60)
    C.conn = game:GetService("RunService").RenderStepped:Connect(function(dt)
        if not gui.Parent or not C.frame or not C.frame.Parent then C.hide(); return end
        elapsedStep += dt
        C.clock += dt
        if elapsedStep + 0.0001 >= interval then
            safelyDraw()
            elapsedStep = math.max(0, elapsedStep % interval)
        end
    end)
    return true
end

function CarIntro.unmount()
    CarIntro.hide()
    if CarIntro.frame then CarIntro.frame:Destroy() end
    local C = CarIntro
    C.frame, C.model, C.base, C.camera, C.body, C.leds = nil, nil, nil, nil, nil, nil
    C.travel, C.lastYaw, C.bodyFade, C.ledFade = nil, nil, nil, nil
    C.px, C.py, C.sw, C.sh = nil, nil, nil, nil
    EmbeddedCar.release()
end

function CarIntro.prepareBackdrop()
    if CarIntro.preparing or not CarIntroEnabled then return end
    CarIntro.preparing = true
    task.spawn(function()
        local deadline = os.clock() + 20
        repeat
            if not gui.Parent or not CarIntroEnabled then break end
            local ok, mounted = pcall(CarIntro.mount)
            if ok and mounted then
                if CarIntro.busy or CarIntro.mode == "parked" then break end
                if main.Visible then
                    local success = pcall(CarIntro.park)
                    if not success then CarIntro.hide() end
                    break
                end
            elseif not ok or EmbeddedCar.state ~= "building" then
                break
            end
            task.wait(.05)
        until os.clock() >= deadline
        CarIntro.preparing = false
    end)
end

function CarIntro.setEnabled(enabled, persistChoice)
    local previous = CarIntroEnabled
    CarIntroEnabled = enabled == true
    carSetting = CarIntroEnabled
    if CarPolicy.managed and persistChoice ~= false then AppleHubCarPreference.write(carSetting) end
    if CarIntro.settingToggle and CarIntro.settingToggle.Get() ~= CarIntroEnabled then
        CarIntro.settingToggle.Set(CarIntroEnabled, true)
    end
    if not CarIntroEnabled and (previous or CarIntro.frame) then
        local reveal = CarIntro.changeMenu
        CarIntro.unmount()
        if reveal then reveal() end
    elseif CarIntroEnabled and main.Visible and not CarIntro.startupPending then
        CarIntro.prepareBackdrop()
    end
    save("immediate", persistChoice ~= false)
end

local desiredWindowOpen, queuedWindowOpen, hasWindowWorker
-- User toggles are edge-triggered, not queued. Ignore extra taps until the
-- actual opening/closing animation (including the car) has settled.
function CarIntro.toggleLocked()
    return CarIntro.startupPending or CarIntro.choiceGate or CarIntro.busy or animating
        or hasWindowWorker == true or os.clock() < (CarIntro.toggleLockUntil or 0)
end

function CarIntro.refreshToggleLock()
    local button = CarIntro.toggleButton
    if not button or not button.Parent then return end
    local function applyLock()
        local locked = CarIntro.toggleLocked()
        button.Active = not locked
        pcall(function() button.Interactable = not locked end)
        return locked
    end
    if not applyLock() or CarIntro.toggleWatcher then return end
    CarIntro.toggleWatcher = true
    task.spawn(function()
        while gui.Parent and button.Parent and CarIntro.toggleLocked() do task.wait(.05) end
        CarIntro.toggleWatcher = false
        if gui.Parent and button.Parent then applyLock() end
    end)
end

local function SetWindowOpen(shouldOpen)
    if not gui.Parent then return end
    desiredWindowOpen = shouldOpen
    if CarIntro.startupPending then return end
    if animating or CarIntro.busy then
        queuedWindowOpen = shouldOpen
        if not hasWindowWorker then
            hasWindowWorker = true
            task.spawn(function()
                while gui.Parent and (animating or CarIntro.busy) do task.wait(0.05) end
                hasWindowWorker = false
                local nextOpen = queuedWindowOpen
                queuedWindowOpen = nil
                if gui.Parent and nextOpen ~= nil then SetWindowOpen(nextOpen) end
            end)
        end
        return
    end
    queuedWindowOpen = nil
    if shouldOpen == main.Visible then return end
    local function apply()
        if not gui.Parent or shouldOpen == main.Visible then return end
        Library._sfx(shouldOpen and "open" or "close")
        local stripVariant = StripVariants[OpenCloseAnimation]
        if stripVariant then
            animating = true
            playStrips(shouldOpen, stripVariant)
        else
            playWindowStyle(shouldOpen, OpenCloseAnimation)
        end
    end
    if not CarIntro.start(shouldOpen, apply) then
        apply()
        if shouldOpen and CarIntroEnabled then CarIntro.prepareBackdrop() end
    end
    CarIntro.refreshToggleLock()
end

local function ToggleWindowOpen()
    if not gui.Parent or CarIntro.toggleLocked() then return false end
    -- This short debounce also covers styles that have no animation.
    CarIntro.toggleLockUntil = os.clock() + .25
    SetWindowOpen(not main.Visible)
    CarIntro.refreshToggleLock()
    return true
end

runThemeTransition = function(applyChange)
    if type(applyChange) ~= "function" then
        return
    end
    if animating then
        pendingThemeAction = applyChange
        return
    end
    if not main.Visible then
        applyChange()
        return
    end

    animating = true
    local W, H = main.Size.X.Offset, main.Size.Y.Offset
    local oldPaper = Theme.Paper
    stripHost.Position = main.Position
    stripHost.Size = main.Size
    local list = buildStrips(W, H, false)
    local cover = new("Frame", {
        Name = "ThemeCover",
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromOffset(W, H),
        BackgroundColor3 = oldPaper,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 59,
        Active = false,
    }, stripHost)
stripHost.Visible = true

local coverIn = TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
local colorTween = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
local revealTween = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local stripeTween = TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local maxStripeDelay = (#list - 1) * 0.025

local function finish()
    stripHost.Visible = false
    for _, child in ipairs(stripHost:GetChildren()) do
        if child ~= stripUIScale then
            child:Destroy()
        end
    end
    animating = false
    flushPendingThemeAction()
end

TweenService:Create(cover, coverIn, { BackgroundTransparency = 0 }):Play()
for i, strip in ipairs(list) do
    task.delay((#list - i) * 0.025, function()
        if not strip.bar.Parent then return end
        TweenService:Create(strip.bar, coverIn, { BackgroundTransparency = 0 }):Play()
        TweenService:Create(strip.stroke, coverIn, { Transparency = 0.4 }):Play()
    end)
end

task.delay(maxStripeDelay + 0.29, function()
    local ok, err = pcall(applyChange)
    if not ok then
        warn("[NierLibrary] Theme transition failed: " .. tostring(err))
    end

    local newPaper, newLine = Theme.Paper, Theme.Line

    for _, strip in ipairs(list) do
        if strip.bar.Parent then
            TweenService:Create(strip.bar, colorTween, { BackgroundColor3 = newPaper }):Play()
            TweenService:Create(strip.stroke, colorTween, { Color = newLine }):Play()
        end
    end
    TweenService:Create(cover, colorTween, { BackgroundColor3 = newPaper }):Play()

    task.delay(0.25, function()

        TweenService:Create(cover, revealTween, { BackgroundTransparency = 1 }):Play()
        for i, strip in ipairs(list) do
            task.delay((i - 1) * 0.025, function()
                if not strip.bar.Parent then return end
                TweenService:Create(strip.bar, stripeTween, { BackgroundTransparency = 1 }):Play()
                TweenService:Create(strip.stroke, stripeTween, { Transparency = 1 }):Play()
            end)
        end
        task.delay(maxStripeDelay + 0.36, finish)
    end)
end)
end

local toggleBtn = new("ImageButton", {
    Name = "ToggleBtn",
    Position = typeof(ToggleConfig.Position) == "UDim2" and ToggleConfig.Position or UDim2.fromScale(0.06, 0.22),
    Size = UDim2.fromOffset(44, 44),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Image = "",
}, gui)
toggleUIScale = new("UIScale", { Scale = ToggleButtonScalePercent / 100 }, toggleBtn)
local tbVisual = new("Frame", {
    Name = "Visual",
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Size = UDim2.fromScale(1, 1),
}, toggleBtn)

local CENTER = Vector2.new(0.5, 0.5)

local tbLabel

local function refreshToggleLabel()
    if not tbLabel then return end
    if main.Visible then
        l10n.set(tbLabel, "Text", ToggleConfig.CloseText or "Close")
    else
        l10n.set(tbLabel, "Text", ToggleConfig.OpenText or "Open")
    end
end

local function buildToggleVisual(style)
    tbVisual:ClearAllChildren()
    toggleBtn.Size = UDim2.fromOffset(58, 58)

    local box = new("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0 }, tbVisual)
    bind(box, "BackgroundColor3", "Accent")
    new("UICorner", { CornerRadius = UDim.new(0, 14) }, box)
    local st = new("UIStroke", { Thickness = 1.5 }, box)
    bind(st, "Color", "Line")

    tbLabel = new("TextLabel", {
        BackgroundTransparency = 1,
        AnchorPoint = CENTER,
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromScale(1, 1),
        Text = "",
        TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center,
        ZIndex = 3,
    }, box)
    bindFont(tbLabel, 14, true)
    bind(tbLabel, "TextColor3", "Cream")
    refreshToggleLabel()
end
buildToggleVisual(MobileStyle)

local function SetMobileStyle(name)
    if not validStyle(name) then return end
    MobileStyle = name
    buildToggleVisual(MobileStyle)
    persistTheme()
end

local function SetOverallScale(percent)
    OverallScalePercent = math.clamp(math.floor((tonumber(percent) or 100) + 0.5), 70, 130)
    if mainUIScale then mainUIScale.Scale = OverallScalePercent / 100 end
    if stripUIScale then stripUIScale.Scale = OverallScalePercent / 100 end
    save()
end

local function SetToggleButtonScale(percent)
    ToggleButtonScalePercent = math.clamp(math.floor((tonumber(percent) or 100) + 0.5), 50, 180)
    if toggleUIScale then toggleUIScale.Scale = ToggleButtonScalePercent / 100 end
    save()
end

main:GetPropertyChangedSignal("Visible"):Connect(refreshToggleLabel)
toggleBtn.Visible = isMobile and not CarIntro.choiceGate
CarIntro.toggleButton = toggleBtn
CarIntro.refreshToggleLock()
function CarIntro.releaseGate()
    CarIntro.choiceGate = false
    toggleBtn.Visible = isMobile
    CarIntro.refreshToggleLock()
end
local tbMoved = makeDraggable(toggleBtn)
toggleBtn.MouseButton1Click:Connect(function()
    if not tbMoved() then
        ToggleWindowOpen()
    end
end)

local FB = { Island = {} }
FB.init = function()
local RunService = game:GetService("RunService")
local IslandApi = FB.Island

local FeedbackTypes = {
    Info    = { glyph = "i" },
    Success = { glyph = "✓", color = Color3.fromRGB(72, 199, 116) },
    Warning = { glyph = "!", color = Color3.fromRGB(245, 178, 50) },
    Error   = { glyph = "✕", color = Color3.fromRGB(235, 87, 87) },
    Confirm = { glyph = "?" },
}
FeedbackTypes.Info.icons = { "lucide-info" }
FeedbackTypes.Success.icons = { "lucide-check", "lucide-check-circle", "lucide-circle-check" }
FeedbackTypes.Warning.icons = { "lucide-alert-triangle", "lucide-triangle-alert", "lucide-alert-circle" }
FeedbackTypes.Error.icons = { "lucide-x", "lucide-x-circle", "lucide-circle-x" }
FeedbackTypes.Confirm.icons = { "lucide-help-circle", "lucide-circle-help" }
local function firstIcon(names)
    if type(names) ~= "table" then return nil end
    for _, n in ipairs(names) do
        local a = resolveIcon(n)
        if a then return a end
    end
    return nil
end
local function placeIcon(parent, o)
    if o.asset then
        return new("ImageLabel", {
            AnchorPoint = o.anchor, Position = o.pos, Size = UDim2.fromOffset(o.px, o.px), BackgroundTransparency = 1,
            Image = o.asset, ImageColor3 = o.fg, ZIndex = o.z,
        }, parent)
    end
    local l = new("TextLabel", {
        AnchorPoint = o.anchor, Position = o.pos, Size = UDim2.fromOffset(o.px + 10, o.px + 10), BackgroundTransparency = 1,
        Text = o.text or "", TextColor3 = o.fg, ZIndex = o.z,
    }, parent)
    bindFont(l, o.textSize or 13, true)
    return l
end
local function feedbackAsset(kind, o)
    if o.Glyph then return nil end
    if type(o.Icon) == "string" then
        local a = resolveIcon(o.Icon)
        if a then return a end
    end
    return firstIcon(FeedbackTypes[kind].icons)
end
local function feedbackKind(name)
    if type(name) == "string" and FeedbackTypes[name] then return name end
    return "Info"
end
local function feedbackColor(kind)
    return FeedbackTypes[kind].color or Theme.Team
end
local function contrastColor(c)
    local lum = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
    if lum > 0.62 then return Color3.fromRGB(20, 20, 22) end
    return Color3.new(1, 1, 1)
end
local function measureText(text, size, font, width)
    local ok, v = pcall(function()
        return TextService:GetTextSize(text, size, font, Vector2.new(width, 10000))
    end)
    if ok and v then return v end
    return Vector2.new(width, size + 2)
end
local function viewportWidth()
    local x = gui.AbsoluteSize.X
    if x <= 0 then x = 800 end
    return x
end
local function sfx(name)
    if Library._sfx then pcall(Library._sfx, name) end
end
local function etween(inst, dur, style, dir, props)
    local t = TweenService:Create(inst, TweenInfo.new(dur, style, dir), props)
    t:Play()
    return t
end

local NOTIFY_W = 320
local MAX_TOASTS = 5
local toastHolder = new("Frame", {
    Name = "Toasts",
    BackgroundTransparency = 1,
    Size = UDim2.fromOffset(NOTIFY_W, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    ZIndex = 300,
}, gui)
local toastLayout = new("UIListLayout", {
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, toastHolder)

local safeTop, topbarBounds = 0, nil
local islandSpace = 0
local function refreshSafeTop()
    local ok, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
    safeTop = ok and math.max(0, inset.Y - gui.AbsolutePosition.Y) or 0
    local hasBounds, bounds = pcall(function() return game:GetService("GuiService").TopbarInset end)
    topbarBounds = hasBounds and bounds or nil
end
refreshSafeTop()
local function applyNotifyPosition()
    local top = string.find(NotifyPosition, "Top", 1, true) ~= nil
    local right = string.find(NotifyPosition, "Right", 1, true) ~= nil
    toastHolder.AnchorPoint = Vector2.new(right and 1 or 0, top and 0 or 1)
    toastHolder.Position = UDim2.new(right and 1 or 0, right and -20 or 20, top and 0 or 1,
        top and (safeTop + islandSpace + 16) or -20)
    toastLayout.VerticalAlignment = top and Enum.VerticalAlignment.Top or Enum.VerticalAlignment.Bottom
    toastLayout.HorizontalAlignment = right and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left
end
applyNotifyPosition()

local function SetNotifyPosition(pos)
    if not containsOption(NotifyPositionOrder, pos) then return end
    NotifyPosition = pos
    applyNotifyPosition()
    persistTheme()
end
local function SetNotifyAnimation(name)
    if not containsOption(NotifyAnimationOrder, name) then return end
    NotifyAnimation = name
    persistTheme()
end

local function normalizeNotify(a, b, c, d)
    local o = {}
    if type(a) == "table" then
        for k, v in pairs(a) do o[k] = v end
    elseif type(b) == "string" then
        o.Title = tostring(a)
        o.Content = b
        if type(c) == "number" then o.Duration = c elseif type(c) == "string" then o.Type = c end
        if type(d) == "string" then o.Type = d end
    else
        o.Content = tostring(a)
        if type(b) == "number" then o.Duration = b end
        if type(c) == "string" then o.Type = c end
    end
    if o.Content == nil then o.Content = o.Text or o.Message or "" end
    o.Content = tostring(o.Content)
    if o.Title ~= nil then o.Title = tostring(o.Title) end
    o.Type = feedbackKind(o.Type)
    return o
end

local activeToasts = {}
local toastOrder = 0

local function Notify(a, b, c, d)
    if CarIntro.choiceGate then return { Dismiss = function() end } end
    local o = normalizeNotify(a, b, c, d)
    if o.Island and IslandEnabled and not resolveLogo(o.Image) then
        local dur = tonumber(o.Duration)
        if not dur or dur ~= dur or dur == math.huge then dur = 3.5 end
        local title = o.Title and o.Title ~= "" and o.Title or nil
        return FB.islandNotice({
            Title = title or o.Content, Text = title and o.Content or nil, Type = o.Type,
            Duration = math.clamp(dur, 0, 5), Sound = o.Sound, Callback = o.Callback,
        })
    end
    local kind = o.Type
    local color = feedbackColor(kind)
    local anim = containsOption(NotifyAnimationOrder, o.Animation) and o.Animation or NotifyAnimation
    local right = string.find(NotifyPosition, "Right", 1, true) ~= nil
    local top = string.find(NotifyPosition, "Top", 1, true) ~= nil
    local side = right and 1 or -1
    local anchorY = top and 0 or 1

    local width = math.max(120, math.min(NOTIFY_W, viewportWidth() - 40))
    local textX, padR = 50, 14
    local textW = width - textX - padR
    local hasTitle = o.Title ~= nil and o.Title ~= ""
    local hasBody = o.Content ~= ""

    toastOrder = toastOrder + 1
    local slot = new("Frame", {
        Name = "Toast",
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(width, 0),
        LayoutOrder = toastOrder,
    }, toastHolder)
    local card = new("CanvasGroup", {
        AnchorPoint = Vector2.new(right and 1 or 0, anchorY),
        Position = UDim2.new(right and 1 or 0, 0, anchorY, 0),
        Size = UDim2.fromOffset(width, 46),
        BorderSizePixel = 0,
        GroupTransparency = 1,
    }, slot)
    bind(card, "BackgroundColor3", function(t)
        return t.Paper:Lerp(t.Cream, 0.12)
    end)

    local titleLab, bodyLab
    local titleH, bodyH = 0, 0
    if hasTitle then
        titleLab = new("TextLabel", {
            BackgroundTransparency = 1, Text = o.Title, TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 3,
        }, card)
        bindFont(titleLab, 13, true)
        bind(titleLab, "TextColor3", "Ink")
        titleH = measureText(titleLab.Text, titleLab.TextSize, titleLab.Font, textW).Y
    end
    if hasBody then
        bodyLab = new("TextLabel", {
            BackgroundTransparency = 1, Text = o.Content, TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 3,
        }, card)
        bindFont(bodyLab, hasTitle and 12 or 13, false)
        bind(bodyLab, "TextColor3", hasTitle and dimInk or "Ink")
        bodyH = measureText(bodyLab.Text, bodyLab.TextSize, bodyLab.Font, textW).Y
    end
    local gap = (hasTitle and hasBody) and 3 or 0
    local height = math.max(46, 12 + titleH + gap + bodyH + 12 + 2)
    local media = resolveLogo(o.Image)
    if media then
        local ratio = math.clamp(tonumber(o.ImageRatio) or 0.5625, 0.2, 1.5)
        local imageHeight = math.clamp(math.floor((width - 28) * ratio), 50, 200)
        new("ImageLabel", {
            Name = "NotificationMedia", BackgroundTransparency = 1,
            Position = UDim2.fromOffset(14, height), Size = UDim2.fromOffset(width - 28, imageHeight),
            Image = media, ScaleType = Enum.ScaleType.Fit, ZIndex = 3,
        }, card)
        height += imageHeight + 12
    end
    card.Size = UDim2.fromOffset(width, height)
    if titleLab then
        titleLab.Position = UDim2.fromOffset(textX, 12)
        titleLab.Size = UDim2.fromOffset(textW, titleH)
    end
    if bodyLab then
        bodyLab.Position = UDim2.fromOffset(textX, 12 + titleH + gap)
        bodyLab.Size = UDim2.fromOffset(textW, bodyH)
    end

    local border = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 5 }, card)
    local stroke = new("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, border)
    bind(stroke, "Color", "Line")
    new("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 4 }, card)
    new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 28, 0.5, 0),
        Size = UDim2.fromOffset(20, 20), Rotation = 45, BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 3,
    }, card)
    placeIcon(card, {
        asset = feedbackAsset(kind, o), text = o.Glyph or FeedbackTypes[kind].glyph, fg = contrastColor(color),
        anchor = Vector2.new(0.5, 0.5), pos = UDim2.new(0, 28, 0.5, 0), px = 12, z = 4, textSize = 13,
    })

    local dur = tonumber(o.Duration) or 4
    local persistent = dur <= 0 or dur == math.huge
    local bar = new("Frame", {
        AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = color, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 4, Visible = not persistent,
    }, card)

    local hit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 8, AutoButtonColor = false }, card)

    local function offsetPos(dx, dy)
        return UDim2.new(right and 1 or 0, dx, anchorY, dy)
    end
    local basePos = offsetPos(0, 0)
    local startPos, exitPos = basePos, basePos
    local inInfo = TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local popScale
    if anim == "Slide" then
        startPos = offsetPos(side * (width + 40), 0); exitPos = startPos
    elseif anim == "Rise" then
        local dy = top and -40 or 40
        startPos = offsetPos(0, dy); exitPos = startPos
        inInfo = TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    elseif anim == "Drop" then
        startPos = offsetPos(0, -70); exitPos = offsetPos(0, -30)
        inInfo = TweenInfo.new(0.6, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
    elseif anim == "Pop" then
        popScale = new("UIScale", { Scale = 0.6 }, card)
        inInfo = TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    elseif anim == "Fade" then
        startPos = offsetPos(0, top and -12 or 12); exitPos = startPos
        inInfo = TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
    elseif anim == "Bounce" then
        startPos = offsetPos(side * (width + 40), 0); exitPos = startPos
        inInfo = TweenInfo.new(0.8, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out)
    end

    local dismissed = false
    local progressTween
    local entry = {}
    local function dismiss()
        if dismissed then return end
        dismissed = true
        for i, e in ipairs(activeToasts) do
            if e == entry then table.remove(activeToasts, i) break end
        end
        if progressTween then pcall(function() progressTween:Cancel() end) end
        local outInfo = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        TweenService:Create(card, outInfo, { Position = exitPos, GroupTransparency = 1 }):Play()
        if popScale then TweenService:Create(popScale, outInfo, { Scale = 0.8 }):Play() end
        task.delay(0.22, function()
            if slot.Parent then
                etween(slot, 0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Size = UDim2.fromOffset(width, 0) })
                task.delay(0.24, function()
                    if slot.Parent then slot:Destroy() end
                end)
            end
        end)
    end
    entry.dismiss = dismiss
    entry.slot = slot
    table.insert(activeToasts, entry)
    if #activeToasts > MAX_TOASTS then
        activeToasts[1].dismiss()
    end

    card.Position = startPos
    etween(slot, 0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, { Size = UDim2.fromOffset(width, height) })
    TweenService:Create(card, inInfo, { Position = basePos }):Play()
    etween(card, 0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, { GroupTransparency = 0 })
    if popScale then TweenService:Create(popScale, inInfo, { Scale = 1 }):Play() end

    if not persistent then
        progressTween = TweenService:Create(bar, TweenInfo.new(dur, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 2) })
        progressTween.Completed:Connect(function(state)
            if state == Enum.PlaybackState.Completed then dismiss() end
        end)
        task.delay(0.3, function()
            if not dismissed then progressTween:Play() end
        end)
    end
    hit.MouseEnter:Connect(function()
        if dismissed then return end
        if progressTween then pcall(function() progressTween:Pause() end) end
        etween(bar, 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { BackgroundTransparency = 0 })
    end)
    hit.MouseLeave:Connect(function()
        if dismissed then return end
        if progressTween then pcall(function() progressTween:Play() end) end
        etween(bar, 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { BackgroundTransparency = 0.25 })
    end)
    hit.MouseButton1Click:Connect(function()
        if type(o.Callback) == "function" then pcall(o.Callback) end
        dismiss()
    end)

    return { Dismiss = dismiss }
end

local DialogAnimationOrder = { "Pop", "Slide", "Drop", "Zoom", "Fade" }

local function CreateDialog(opts)
    local o = {}
    if type(opts) == "table" then
        for k, v in pairs(opts) do o[k] = v end
    else
        o.Content = tostring(opts)
    end
    o.Title = tostring(o.Title or "Dialog")
    o.Content = tostring(o.Content or "")
    local kind = feedbackKind(o.Type)
    local color = feedbackColor(kind)
    local anim = containsOption(DialogAnimationOrder, o.Animation) and o.Animation or "Pop"
    local dismissable = o.Dismissable ~= false
    local buttons = o.Buttons
    if type(buttons) ~= "table" or #buttons == 0 then
        buttons = { { Text = "OK", Style = "Primary" } }
    end

    local width = math.min(tonumber(o.Width) or 340, viewportWidth() - 32)
    local pad = 20
    local innerW = width - pad * 2

    local overlay = new("TextButton", {
        Name = "DialogOverlay",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        Active = true,
        ZIndex = 200,
    }, gui)
    local card = new("CanvasGroup", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(width, 120),
        BorderSizePixel = 0,
        GroupTransparency = 1,
        Active = true,
        ZIndex = 201,
    }, overlay)
    bind(card, "BackgroundColor3", "Paper")
    local cardScale = new("UIScale", { Scale = 1 }, card)

    new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(pad + 10, 31),
        Size = UDim2.fromOffset(18, 18), Rotation = 45, BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 202,
    }, card)
    placeIcon(card, {
        asset = feedbackAsset(kind, o), text = o.Glyph or FeedbackTypes[kind].glyph, fg = contrastColor(color),
        anchor = Vector2.new(0.5, 0.5), pos = UDim2.fromOffset(pad + 10, 31), px = 11, z = 203, textSize = 12,
    })
    local titleLab = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(pad + 30, 18), Size = UDim2.fromOffset(innerW - 30, 26),
        Text = o.Title, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 202,
    }, card)
    bindFont(titleLab, 15, true)
    bind(titleLab, "TextColor3", "Ink")

    local y = 54
    if o.Content ~= "" then
        local body = new("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(pad, y), Text = o.Content, TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 202,
        }, card)
        bindFont(body, 13, false)
        bind(body, "TextColor3", dimInk)
        local bh = measureText(body.Text, body.TextSize, body.Font, innerW).Y
        body.Size = UDim2.fromOffset(innerW, bh)
        y = y + bh + 14
    else
        y = y - 4
    end

    local inputBox
    if o.Input then
        local cfg = type(o.Input) == "table" and o.Input or {}
        inputBox = new("TextBox", {
            Position = UDim2.fromOffset(pad, y), Size = UDim2.fromOffset(innerW, 34), BorderSizePixel = 0,
            Text = tostring(cfg.Default or ""), PlaceholderText = tostring(cfg.Placeholder or ""),
            ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 202,
        }, card)
        bind(inputBox, "BackgroundColor3", inputColor)
        bind(inputBox, "TextColor3", "Ink")
        bindFont(inputBox, 13, false)
        new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, inputBox)
        local ist = new("UIStroke", { Thickness = 1 }, inputBox)
        bind(ist, "Color", "Line")
        inputBox.Focused:Connect(function() etween(ist, 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Color = color }) end)
        inputBox.FocusLost:Connect(function() ist.Color = Theme.Line end)
        y = y + 34 + 14
    end

    local closed = false
    local keyConn
    local function close()
        if closed then return end
        closed = true
        if keyConn then keyConn:Disconnect() end
        etween(overlay, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { BackgroundTransparency = 1 })
        etween(card, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { GroupTransparency = 1 })
        if anim == "Pop" or anim == "Zoom" then
            etween(cardScale, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { Scale = 0.9 })
        elseif anim == "Slide" then
            etween(card, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { Position = UDim2.new(0.5, 0, 0.5, 60) })
        elseif anim == "Drop" then
            etween(card, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { Position = UDim2.new(0.5, 0, 0.5, -40) })
        end
        sfx("close")
        task.delay(0.24, function()
            if overlay.Parent then overlay:Destroy() end
        end)
        if type(o.OnClose) == "function" then pcall(o.OnClose) end
    end

    local function run(def)
        local keep = false
        if type(def.Callback) == "function" then
            local ok, ret = pcall(def.Callback, inputBox and inputBox.Text or nil)
            if ok and ret == false then keep = true end
        end
        if not keep and def.AutoClose ~= false then close() end
    end

    local nBtn = #buttons
    local horizontal = nBtn <= 2
    local btnH, btnGap = 36, 8
    local primaryDef
    local function styleButton(btn, style)
        if style == "Danger" then
            btn.BackgroundColor3 = Color3.fromRGB(217, 64, 64)
            btn.TextColor3 = Color3.new(1, 1, 1)
        elseif style == "Secondary" then
            bind(btn, "BackgroundColor3", "Row")
            bind(btn, "TextColor3", "Ink")
            local st = new("UIStroke", { Thickness = 1 }, btn)
            bind(st, "Color", "Line")
        else
            bind(btn, "BackgroundColor3", "Accent")
            bind(btn, "TextColor3", "Cream")
        end
    end
    for i, def in ipairs(buttons) do
        local bw = horizontal and math.floor((innerW - btnGap * (nBtn - 1)) / nBtn) or innerW
        local bx = horizontal and (pad + (i - 1) * (bw + btnGap)) or pad
        local by = horizontal and y or (y + (i - 1) * (btnH + btnGap))
        local style = def.Style or (i == nBtn and "Primary" or "Secondary")
        if style ~= "Secondary" and not primaryDef then primaryDef = def end
        local btn = new("TextButton", {
            Position = UDim2.fromOffset(bx, by), Size = UDim2.fromOffset(bw, btnH), BorderSizePixel = 0,
            Text = tostring(def.Text or "OK"), AutoButtonColor = false, ZIndex = 202,
        }, card)
        bindFont(btn, 13, true)
        styleButton(btn, style)
        local hov = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 203, Active = false }, btn)
        local bs = new("UIScale", { Scale = 1 }, btn)
        btn.MouseEnter:Connect(function() etween(hov, 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { BackgroundTransparency = 0.88 }) end)
        btn.MouseLeave:Connect(function()
            etween(hov, 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { BackgroundTransparency = 1 })
            etween(bs, 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Scale = 1 })
        end)
        btn.MouseButton1Down:Connect(function() etween(bs, 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Scale = 0.96 }) end)
        btn.MouseButton1Up:Connect(function() etween(bs, 0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 }) end)
        btn.MouseButton1Click:Connect(function() run(def) end)
    end
    if horizontal then
        y = y + btnH
    else
        y = y + nBtn * btnH + (nBtn - 1) * btnGap
    end
    local height = y + 18
    card.Size = UDim2.fromOffset(width, height)

    local border = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 210, Active = false }, card)
    local bst = new("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, border)
    bind(bst, "Color", "Line")
    new("Frame", { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 205 }, card)

    local function shake()
        task.spawn(function()
            for _, dx in ipairs({ 9, -9, 6, -6, 0 }) do
                if closed then return end
                etween(card, 0.045, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, { Position = UDim2.new(0.5, dx, 0.5, 0) })
                task.wait(0.045)
            end
        end)
    end
    overlay.MouseButton1Click:Connect(function()
        if dismissable then
            if type(o.OnCancel) == "function" then pcall(o.OnCancel) end
            close()
        else
            shake()
        end
    end)
    keyConn = connect(UserInputService.InputBegan, function(input, processed)
        if closed then return end
        if input.KeyCode == Enum.KeyCode.Escape and dismissable then
            if type(o.OnCancel) == "function" then pcall(o.OnCancel) end
            close()
        elseif input.KeyCode == Enum.KeyCode.Return and not processed and primaryDef then
            run(primaryDef)
        end
    end)

    sfx("open")
    local info = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    etween(overlay, 0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { BackgroundTransparency = 0.45 })
    etween(card, 0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, { GroupTransparency = 0 })
    if anim == "Pop" then
        cardScale.Scale = 0.82
        TweenService:Create(cardScale, info, { Scale = 1 }):Play()
    elseif anim == "Zoom" then
        cardScale.Scale = 1.2
        etween(cardScale, 0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, { Scale = 1 })
    elseif anim == "Slide" then
        card.Position = UDim2.new(0.5, 0, 0.5, 80)
        etween(card, 0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, { Position = UDim2.fromScale(0.5, 0.5) })
    elseif anim == "Drop" then
        card.Position = UDim2.new(0.5, 0, 0.5, -140)
        etween(card, 0.6, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out, { Position = UDim2.fromScale(0.5, 0.5) })
    end
    if inputBox then
        task.delay(0.3, function()
            if not closed and inputBox.Parent then pcall(function() inputBox:CaptureFocus() end) end
        end)
    end

    return {
        Close = close,
        Instance = card,
        GetInput = function() return inputBox and inputBox.Text or nil end,
    }
end

local function Confirm(title, content, onYes, onNo)
    return CreateDialog({
        Title = title, Content = content, Type = "Confirm",
        Buttons = {
            { Text = "Cancel", Style = "Secondary", Callback = onNo },
            { Text = "Confirm", Style = "Primary", Callback = onYes },
        },
    })
end

local function Prompt(title, content, placeholder, callback)
    return CreateDialog({
        Title = title, Content = content, Type = "Info",
        Input = { Placeholder = placeholder },
        Buttons = {
            { Text = "Cancel", Style = "Secondary" },
            { Text = "OK", Style = "Primary", Callback = callback },
        },
    })
end

local ISL_BG = Color3.fromRGB(8, 8, 10)
local ISL_IDLE_H = 30
local IS = {
    state = "hidden", token = 0, group = nil, activity = nil,
    scaleStamp = 0, pressInput = nil, pressStarted = nil, nextIdlePop = 0,
    style = nil, color = nil, timer = nil,
}
local IslandIdleEnabled = Config.IslandIdle ~= false
local E_ = Enum.EasingStyle
local D_ = Enum.EasingDirection
local WHITE = Color3.new(1, 1, 1)

local IslandKinds = {
    Info     = { names = { "lucide-info" }, dur = 3.5 },
    Success  = { names = { "lucide-check" }, color = Color3.fromRGB(52, 199, 89), burst = 9, dur = 2.8 },
    Failure  = { names = { "lucide-x" }, color = Color3.fromRGB(255, 69, 58), shake = true, ripple = true, dur = 3.2 },
    Warning  = { names = { "lucide-alert-triangle" }, color = Color3.fromRGB(255, 159, 10), ripple = true, dur = 3.5 },
    Question = { names = { "lucide-help-circle" }, color = Color3.fromRGB(10, 132, 255), ripple = true, dur = 0 },
    Waiting  = { names = { "lucide-clock" }, color = Color3.fromRGB(10, 132, 255), dur = 0 },
    Working  = { names = { "lucide-loader" }, icon = "spinner", dur = 0 },
    Download = { names = { "lucide-download" }, icon = "ring", color = Color3.fromRGB(10, 132, 255), dur = 0, percent = true },
    Navigate = { names = { "lucide-arrow-up" }, icon = "arrow", color = Color3.fromRGB(48, 209, 88), dur = 0, bigValue = true },
    Purchase = { names = { "lucide-shopping-bag" }, color = Color3.fromRGB(255, 204, 0), burst = 20, ripple = true, dur = 3.4 },
    Timer    = { names = { "lucide-timer" }, icon = "ring", color = Color3.fromRGB(255, 159, 10), dur = 0, bigValue = true },
}
local KindAlias = {
    Error = "Failure", Fail = "Failure", Failed = "Failure", Loading = "Working", Busy = "Working", Wait = "Waiting",
    Buy = "Purchase", Bought = "Purchase", Map = "Navigate", Directions = "Navigate", Countdown = "Timer", Done = "Success",
    Confirm = "Question", Ask = "Question", Prompt = "Question",
}
local function islandKindName(a)
    local n = a.Kind or a.Type
    if type(n) ~= "string" then return "Info" end
    n = KindAlias[n] or n
    if IslandKinds[n] then return n end
    return "Info"
end
local DirectionAngle = {
    Straight = 0, Right = 90, Left = -90, SlightRight = 45, SlightLeft = -45, SharpRight = 135, SharpLeft = -135,
    UTurn = 180, Back = 180,
}

local function islandDock(width, extraX, extraY)
    local vw = viewportWidth()
    local ox, oy = 0, IslandOptions.Offset
    local bounds = topbarBounds
    if bounds and oy < safeTop then
        local rootX = gui.AbsolutePosition.X
        local half = (width or 84) * 0.55 + 5
        local l = math.max(0, bounds.Min.X - rootX) + half
        local r = math.min(vw, bounds.Max.X - rootX) - half
        if l <= r then
            ox = math.clamp(vw * 0.5, l, r) - vw * 0.5
        else
            oy = safeTop + IslandOptions.Offset
        end
    end
    return UDim2.new(0.5, ox + (extraX or 0), 0, math.max(2, oy + (extraY or 0)))
end

local islandWidth, islandHeight = 84, 0
local islandFrame = new("Frame", {
    Name = "DynamicIsland",
    AnchorPoint = Vector2.new(0.5, 0),
    Position = islandDock(islandWidth),
    Size = UDim2.fromOffset(124, ISL_IDLE_H),
    BackgroundColor3 = ISL_BG,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Visible = false,
    ZIndex = 400,
}, gui)
local islandCorner = new("UICorner", { CornerRadius = UDim.new(0, ISL_IDLE_H / 2) }, islandFrame)
local islandStroke = new("UIStroke", { Color = WHITE, Transparency = 0.9, Thickness = 1 }, islandFrame)
local islandScale = new("UIScale", { Scale = 1 }, islandFrame)

local function reserveIsland(h)
    islandHeight = h
    local bottom = h > 0 and islandDock(islandWidth).Y.Offset + math.ceil(h * 1.12) or 0
    islandSpace = math.max(0, bottom - safeTop)
    applyNotifyPosition()
end
local function repositionIsland()
    refreshSafeTop()
    islandFrame.Position = islandDock(islandWidth)
    reserveIsland(islandHeight)
end
connect(gui:GetPropertyChangedSignal("AbsoluteSize"), repositionIsland)
connect(gui:GetPropertyChangedSignal("AbsolutePosition"), repositionIsland)
pcall(function()
    connect(game:GetService("GuiService"):GetPropertyChangedSignal("TopbarInset"), repositionIsland)
end)

local function mkGroup(name)
    return new("CanvasGroup", {
        Name = name, BackgroundTransparency = 1, BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1), GroupTransparency = 1, Visible = false, ZIndex = 401,
    }, islandFrame)
end
local gIdle, gBanner = mkGroup("Idle"), mkGroup("Banner")

local function islLabel(parent, size, bold, alpha)
    local l = new("TextLabel", {
        BackgroundTransparency = 1, TextColor3 = WHITE, TextTransparency = alpha or 0,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "", ZIndex = 402,
    }, parent)
    bindFont(l, size, bold)
    return l
end
local idleDot = new("Frame", {
    Name = "IdleDot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(7, 7), BorderSizePixel = 0, ZIndex = 402,
}, gIdle)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, idleDot)
bind(idleDot, "BackgroundColor3", "Team")
local idleIcon = new("ImageLabel", {
    Name = "IdleImage", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1, ZIndex = 402,
}, gIdle)
bind(idleIcon, "ImageColor3", "Team")
local function refreshIdleMarker()
    idleDot.Visible = IslandOptions.Marker == "Dot"
    idleIcon.Visible = IslandOptions.Marker == "Icon"
    idleIcon.Image = resolveLogo(IslandOptions.IdleIcon) or ""
end
refreshIdleMarker()

local bnIcon = new("Frame", {
    Position = UDim2.fromOffset(14, 13), Size = UDim2.fromOffset(30, 30), BorderSizePixel = 0, ZIndex = 402,
}, gBanner)
local bnIconCorner = new("UICorner", { CornerRadius = UDim.new(1, 0) }, bnIcon)
local bnIconScale = new("UIScale", { Scale = 1 }, bnIcon)
local bnImage = new("ImageLabel", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62),
    BackgroundTransparency = 1, Image = "", Visible = false, ZIndex = 404,
}, bnIcon)

local RING_N = 16
local ringHost = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 403 }, bnIcon)
local ringSegs = {}
for i = 1, RING_N do
    local ang = (i - 1) / RING_N * math.pi * 2 - math.pi / 2
    local seg = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, math.cos(ang) * 11.5, 0.5, math.sin(ang) * 11.5),
        Size = UDim2.fromOffset(2.6, 6.5), Rotation = math.deg(ang) - 90, BorderSizePixel = 0, ZIndex = 404,
    }, ringHost)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, seg)
    ringSegs[i] = seg
end
local ringLit = -1
local function ringSet(p, color)
    p = math.clamp(p or 0, 0, 1)
    local lit = math.floor(p * RING_N + 0.5)
    if lit == ringLit then return end
    ringLit = lit
    for i = 1, RING_N do
        local seg = ringSegs[i]
        seg.BackgroundColor3 = color
        seg.BackgroundTransparency = i <= lit and 0 or 0.82
    end
end
local function ringChase(t, color)
    local head = math.floor(t * 13) % RING_N
    for i = 1, RING_N do
        local d = (head - (i - 1)) % RING_N
        local seg = ringSegs[i]
        seg.BackgroundColor3 = color
        seg.BackgroundTransparency = 0.06 + 0.88 * (d / (RING_N - 1))
    end
end

local bnTitle = islLabel(gBanner, 13, true)
bnTitle.Position = UDim2.fromOffset(54, 11)
bnTitle.Size = UDim2.fromOffset(150, 16)
local bnSub = islLabel(gBanner, 11, false, 0.4)
bnSub.Position = UDim2.fromOffset(54, 28)
bnSub.Size = UDim2.fromOffset(150, 14)
local bnValue = islLabel(gBanner, 14, true)
bnValue.AnchorPoint = Vector2.new(1, 0.5)
bnValue.Position = UDim2.new(1, -16, 0, 28)
bnValue.Size = UDim2.fromOffset(60, 24)
bnValue.TextXAlignment = Enum.TextXAlignment.Right
local bnBarBg = new("Frame", {
    Position = UDim2.fromOffset(54, 52), Size = UDim2.new(1, -70, 0, 4), BackgroundColor3 = WHITE,
    BackgroundTransparency = 0.85, BorderSizePixel = 0, Visible = false, ZIndex = 402,
}, gBanner)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, bnBarBg)
local bnBarFill = new("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0, ZIndex = 403 }, bnBarBg)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, bnBarFill)

local bnActions, bnActionDef, bnActionBase, bnActionIcon, bnActionText = {}, {}, {}, {}, {}
local function setActionContent(i, def, width, color)
    local label, icon = bnActionText[i], bnActionIcon[i]
    l10n.set(label, "Text", tostring(def.Text or "OK"))
    label.TextColor3 = color
    icon.ImageColor3 = color
    local textWidth = math.ceil(measureText(label.Text, label.TextSize, label.Font, 600).X) + 2
    local asset = resolveIcon(def.Icon)
    local iconUnit, gap, pad = 14, 7, 7
    local hasIcon = asset ~= nil and textWidth + iconUnit + gap + pad * 2 <= width
    local labelWidth = math.max(0, math.min(textWidth, width - pad * 2))
    local span = labelWidth + (hasIcon and iconUnit + gap or 0)
    local start = math.floor((width - span) * 0.5)
    icon.Image, icon.Visible = asset or "", hasIcon
    icon.Position = UDim2.new(0, start, 0.5, 0)
    label.Position = UDim2.fromOffset(start + (hasIcon and iconUnit + gap or 0), 0)
    label.Size = UDim2.new(0, labelWidth, 1, 0)
end
local islandHit
for i = 1, 3 do
    local b = new("TextButton", {
        BackgroundColor3 = WHITE, BackgroundTransparency = 0.88, BorderSizePixel = 0,
        Text = "", TextColor3 = WHITE, AutoButtonColor = false, Visible = false, ZIndex = 405,
    }, gBanner)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
    bnActionIcon[i] = new("ImageLabel", {
        Name = "ActionIcon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, Visible = false, Active = false, ZIndex = 406,
    }, b)
    bnActionText[i] = islLabel(b, 12, true)
    bnActionText[i].Name = "ActionText"
    bnActionText[i].Active = false
    bnActionText[i].ZIndex = 406
    bnActionText[i].TextXAlignment = Enum.TextXAlignment.Center
    b.MouseEnter:Connect(function()
        etween(b, 0.12, E_.Quad, D_.Out, { BackgroundTransparency = math.max(0, (bnActionBase[i] or 0.88) - 0.12) })
    end)
    b.MouseLeave:Connect(function()
        etween(b, 0.12, E_.Quad, D_.Out, { BackgroundTransparency = bnActionBase[i] or 0.88 })
    end)
    b.Activated:Connect(function()
        local def = bnActionDef[i]
        if IS.state ~= "banner" or not def then return end
        local tok = IS.token
        if def and type(def.Callback) == "function" then pcall(def.Callback) end
        if def and def.Keep then
            setActionContent(i, def, b.Size.X.Offset, b.TextColor3)
        elseif IS.token == tok then
            IS.goIdle()
        end
    end)
    bnActions[i] = b
end

islandHit = new("TextButton", {
    Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 410,
}, islandFrame)

local function islandMorph(w, h, anim)
    if not containsOption(IslandAnimationOrder, anim) then anim = IslandAnimation end
    if IslandOptions.Effects == "Off" then anim = "Instant"
    elseif IslandOptions.Effects == "Soft" and anim ~= "Instant" then anim = "Glide" end
    local my = IS.token
    local function size(dur, style, dir, ww, hh)
        return etween(islandFrame, dur, style, dir or D_.Out, { Size = UDim2.fromOffset(ww or w, hh or h) })
    end
    local radius = UDim.new(0, math.min(h / 2, 28))
    islandWidth = w
    local position = islandDock(w)
    etween(islandFrame, anim == "Instant" and 0 or .18, E_.Sine, D_.Out, { Position = position })
    if anim == "Instant" then
        etween(islandFrame, 0, E_.Linear, D_.Out, { Size = UDim2.fromOffset(w, h), Position = position })
        etween(islandCorner, 0, E_.Linear, D_.Out, { CornerRadius = radius })
        return
    end
    etween(islandCorner, 0.35, E_.Quint, D_.Out, { CornerRadius = radius })
    if anim == "Glide" then
        size(0.26, E_.Sine)
    elseif anim == "Spring" then
        size(0.5, E_.Back)
    elseif anim == "Stretch" then
        size(0.26, E_.Quint, D_.Out, w, islandFrame.Size.Y.Offset)
        task.delay(0.14, function()
            if IS.token == my then size(0.45, E_.Back) end
        end)
    elseif anim == "Drop" then
        size(0.3, E_.Quint)
        islandFrame.Position = islandDock(w, 0, -28)
        etween(islandFrame, 0.65, E_.Bounce, D_.Out, { Position = islandDock(islandWidth) })
    elseif anim == "Morph" then
        size(0.8, E_.Elastic)
    elseif anim == "Bounce" then
        size(0.65, E_.Bounce)
    else
        size(0.22, E_.Quint)
    end
end

local function islandRipple(color, w, h, strength)
    if not islandFrame.Visible or IslandOptions.Effects ~= "Full" then return end
    strength = strength or 1
    local ring = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0), Position = islandDock(islandWidth), Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 399,
    }, gui)
    new("UICorner", { CornerRadius = UDim.new(0, math.min(h / 2, 28)) }, ring)
    local st = new("UIStroke", { Color = color, Thickness = 2, Transparency = 0.15 }, ring)
    etween(ring, 0.7, E_.Quint, D_.Out, { Size = UDim2.fromOffset(w + 44 * strength, h + 26 * strength) })
    etween(st, 0.7, E_.Quad, D_.Out, { Transparency = 1, Thickness = 0.5 })
    task.delay(0.75, function()
        if ring.Parent then ring:Destroy() end
    end)
end

local function islandGlow(color)
    islandStroke.Color = color
    islandStroke.Thickness = 2
    islandStroke.Transparency = 0.15
    etween(islandStroke, 0.9, E_.Quad, D_.Out, { Transparency = 0.9, Thickness = 1, Color = WHITE })
end

local function islandShake(my)
    task.delay(0.3, function()
        for _, dx in ipairs({ 7, -7, 5, -5, 3, 0 }) do
            if IS.token ~= my or not islandFrame.Parent or IslandOptions.Effects ~= "Full" then return end
            etween(islandFrame, 0.04, E_.Sine, D_.Out, { Position = islandDock(islandWidth, dx) })
            task.wait(0.04)
        end
    end)
end

local ConfettiPalette = {
    Color3.fromRGB(255, 204, 0), Color3.fromRGB(255, 69, 58), Color3.fromRGB(10, 132, 255),
    Color3.fromRGB(52, 199, 89), Color3.fromRGB(191, 90, 242), Color3.fromRGB(255, 255, 255),
}
local function islandBurst(color, count, w, h)
    if not islandFrame.Visible then return end
    local pos = islandDock(w)
    local ox = pos.X.Offset - (w / 2) + 29
    local oy = pos.Y.Offset + h / 2
    for i = 1, count do
        local sz = math.random(4, 7)
        local part = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, ox, 0, oy), Size = UDim2.fromOffset(sz, sz),
            BackgroundColor3 = (i % 3 == 0) and color or ConfettiPalette[math.random(1, #ConfettiPalette)],
            BorderSizePixel = 0, Rotation = math.random(0, 180), ZIndex = 420,
        }, gui)
        if i % 2 == 0 then new("UICorner", { CornerRadius = UDim.new(1, 0) }, part) end
        local ang = math.random() * math.pi * 2
        local r = math.random(26, 72)
        local dx, dy = math.cos(ang) * r, math.sin(ang) * r
        etween(part, 0.4, E_.Quad, D_.Out, { Position = UDim2.new(0.5, ox + dx, 0, oy + dy), Rotation = math.random(-200, 200) })
        task.delay(0.38, function()
            if part.Parent then
                etween(part, 0.6, E_.Quad, D_.In, {
                    Position = UDim2.new(0.5, ox + dx * 1.2, 0, oy + dy + 46), BackgroundTransparency = 1,
                })
            end
        end)
        task.delay(1.1, function()
            if part.Parent then part:Destroy() end
        end)
    end
end

local function showGroup(target, slow)
    if IS.group == target and target.Visible then return end
    IS.group = target
    for _, g in ipairs({ gIdle, gBanner }) do
        if g ~= target then
            g.Visible = false
            etween(g, 0, E_.Linear, D_.Out, { GroupTransparency = 1 })
        end
    end
    target.Visible = true
    if IslandOptions.Effects == "Off" then
        etween(target, 0, E_.Linear, D_.Out, { GroupTransparency = 0 })
    else
        target.GroupTransparency = 1
        etween(target, slow and 0.28 or 0.18, E_.Sine, D_.Out, { GroupTransparency = 0 })
    end
end

local function islandAppear(h)
    if IS.state ~= "hidden" then return end
    islandFrame.Visible = true
    islandFrame.Size = UDim2.fromOffset(h, h)
    islandCorner.CornerRadius = UDim.new(0, h / 2)
    if IslandOptions.Effects ~= "Full" then
        etween(islandFrame, 0, E_.Linear, D_.Out, { BackgroundTransparency = 0 })
        etween(islandStroke, 0, E_.Linear, D_.Out, { Transparency = 0.9 })
        etween(islandScale, 0, E_.Linear, D_.Out, { Scale = 1 })
        return
    end
    islandFrame.BackgroundTransparency = 1
    islandStroke.Transparency = 1
    islandScale.Scale = 0.6
    etween(islandFrame, 0.2, E_.Sine, D_.Out, { BackgroundTransparency = 0 })
    etween(islandStroke, 0.2, E_.Sine, D_.Out, { Transparency = 0.9 })
    etween(islandScale, 0.45, E_.Back, D_.Out, { Scale = 1 })
end

local PRESS_UP = 0.12
local function scaleUp(target)
    IS.scaleStamp = IS.scaleStamp + 1
    etween(islandScale, PRESS_UP, E_.Quad, D_.Out, { Scale = target })
    return IS.scaleStamp
end

local function returnToNormal(stamp, waitTime)
    task.delay(waitTime, function()
        if stamp ~= IS.scaleStamp or IS.state == "hidden" or not islandFrame.Parent then return end
        IS.pressStarted = nil
        etween(islandScale, 0.22, E_.Sine, D_.Out, { Scale = 1 })
    end)
end

local function softPop(scale)
    if IS.state == "hidden" or IS.pressStarted or IslandOptions.Effects == "Off" then return end
    returnToNormal(scaleUp(scale), PRESS_UP)
end

local function releasePress()
    if not IS.pressInput then return end
    IS.pressInput = nil
    local now = os.clock()
    IS.nextIdlePop = now + 2.8
    returnToNormal(IS.scaleStamp, math.max(0, PRESS_UP - (now - IS.pressStarted)))
end

function IS.hide()
    if IS.pendingAsk and IS.pendingAsk.exclusive then return end
    if IS.pendingAsk then IS.pendingAsk.finish(false, "dismissed") end
    if IS.state == "hidden" then return end
    IS.token = IS.token + 1
    local my = IS.token
    IS.state = "hidden"
    IS.group = nil
    IS.activity = nil
    IS.style = nil
    IS.timer = nil
    IS.pressInput, IS.pressStarted = nil, nil
    IS.scaleStamp = IS.scaleStamp + 1
    if IslandOptions.Effects ~= "Full" then
        islandFrame.Visible = false
        gIdle.Visible, gBanner.Visible = false, false
        reserveIsland(0)
        return
    end
    for _, g in ipairs({ gIdle, gBanner }) do
        etween(g, 0.12, E_.Quad, D_.Out, { GroupTransparency = 1 })
    end
    etween(islandScale, 0.3, E_.Quint, D_.In, { Scale = 0.6 })
    etween(islandFrame, 0.3, E_.Quad, D_.In, { BackgroundTransparency = 1 })
    etween(islandStroke, 0.3, E_.Quad, D_.In, { Transparency = 1 })
    task.delay(0.34, function()
        if IS.token == my and IS.state == "hidden" then
            islandFrame.Visible = false
            for _, g in ipairs({ gIdle, gBanner }) do g.Visible = false end
            reserveIsland(0)
        end
    end)
end

function IS.goIdle()
    if IS.pendingAsk and IS.pendingAsk.exclusive then return end
    if CarIntro.choiceGate then IS.hide(); return end
    if IS.pendingAsk then IS.pendingAsk.finish(false, "dismissed") end
    if not IslandEnabled or not IslandIdleEnabled then
        IS.hide()
        return
    end
    IS.token = IS.token + 1
    IS.style = nil
    IS.timer = nil
    refreshIdleMarker()
    islandHit.Visible = true
    local w = math.min(IslandOptions.IdleWidth, math.max(40, viewportWidth() - 24))
    islandAppear(ISL_IDLE_H)
    IS.state = "idle"
    IS.activity = nil
    IS.nextIdlePop = os.clock() + 2.8
    -- Remove banner contents before reducing its dimensions.
    bnTitle.Text, bnSub.Text, bnValue.Text = "", "", ""
    bnValue.Visible = false
    gBanner.Visible = false
    showGroup(gIdle)
    islandMorph(w, ISL_IDLE_H, "Glide")
    local token = IS.token
    task.delay(0.45, function() if IS.token == token then reserveIsland(ISL_IDLE_H) end end)
    showGroup(gIdle)
end

function IS.bounce()
    if IS.state ~= "idle" then return end
    IS.nextIdlePop = os.clock() + 2.8
    softPop(1.025)
end

function IS.pulse(color)
    if IS.state ~= "idle" or IslandOptions.Effects == "Off" then return end
    if IslandOptions.Effects == "Soft" then softPop(1.015); return end
    color = color or Theme.Team
    local w, h = islandFrame.Size.X.Offset, islandFrame.Size.Y.Offset
    islandRipple(color, w, h, 0.5)
    idleDot.BackgroundColor3 = color
    etween(idleDot, 0.18, E_.Back, D_.Out, { Size = UDim2.fromOffset(11, 11) })
    task.delay(0.2, function()
        etween(idleDot, 0.3, E_.Quad, D_.Out, { Size = UDim2.fromOffset(7, 7), BackgroundColor3 = Theme.Team })
    end)
end

local function fmtTime(sec)
    sec = math.max(0, math.ceil(sec))
    local h = math.floor(sec / 3600)
    local m = math.floor((sec % 3600) / 60)
    local s = sec % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
    return string.format("%02d:%02d", m, s)
end

local function applyIcon(style, color, a)
    local mode = style.icon or "image"
    local asset = resolveLogo(a.Icon) or firstIcon(style.names) or resolveIcon("lucide-info")
    local ring = mode == "ring" or mode == "spinner"
    IS.mode = mode
    ringHost.Visible = ring
    bnIcon.BackgroundTransparency = ring and 1 or 0
    bnIcon.BackgroundColor3 = color
    bnIconCorner.CornerRadius = mode == "arrow" and UDim.new(0, 9) or UDim.new(1, 0)
    bnImage.Image = asset or ""
    bnImage.Visible = asset ~= nil
    bnImage.ImageColor3 = ring and color:Lerp(WHITE, 0.4) or contrastColor(color)
    bnImage.Size = ring and UDim2.fromScale(0.40, 0.40) or UDim2.fromScale(0.57, 0.57)
    bnImage.Rotation = 0
    ringLit = -1
end

local function arrowAngleOf(a)
    local d = a.Direction
    if type(d) == "number" then return d end
    if type(d) == "string" and DirectionAngle[d] then return DirectionAngle[d] end
    return 0
end

function IS.showBanner(a, isUpdate)
    if not IslandEnabled then return end
    if not isUpdate then
        local pa = IS.pendingAsk
        if pa and pa.activity ~= a then
            if pa.exclusive then return false end
            pa.finish(false, "replaced")
        end
        IS.token = IS.token + 1
        IS.timer = nil
    end
    local my = IS.token
    local wasBanner = IS.state == "banner"
    local kindName = islandKindName(a)
    local style = IslandKinds[kindName]
    local kindChanged = IS.style ~= style
    local color = typeof(a.Color) == "Color3" and a.Color or style.color or Theme.Team
    IS.activity = a
    IS.style = style
    IS.color = color
    if kindChanged or not isUpdate or IS.iconOverride ~= a.Icon or IS.iconColor ~= color then
        IS.iconOverride, IS.iconColor = a.Icon, color
        applyIcon(style, color, a)
    end
    local mode = IS.mode or style.icon

    local title = tostring(a.Title or "")
    l10n.set(bnTitle, "Text", title)
    bnTitle.MaxVisibleGraphemes = -1
    l10n.set(bnSub, "Text", tostring(a.Text or ""))
    bnSub.Visible = bnSub.Text ~= ""
    local valueText = a.Value ~= nil and tostring(a.Value) or ""
    if valueText == "" and style.percent and a.Progress ~= nil then
        valueText = tostring(math.floor(math.clamp(tonumber(a.Progress) or 0, 0, 1) * 100 + 0.5)) .. "%"
    end
    bnValue.TextSize = math.floor((style.bigValue and 18 or 14) * FontScale + 0.5)
    bnValue.Text = valueText
    local hasValue = valueText ~= ""
    bnValue.Visible = hasValue

    local hasProg = a.Progress ~= nil
    local ringMode = mode == "ring"
    bnBarBg.Visible = hasProg and not ringMode
    bnBarFill.BackgroundColor3 = color
    if hasProg then
        local p = math.clamp(tonumber(a.Progress) or 0, 0, 1)
        if ringMode then
            ringSet(p, color:Lerp(WHITE, 0.25))
        else
            etween(bnBarFill, 0.25, E_.Quad, D_.Out, { Size = UDim2.fromScale(p, 1) })
        end
    elseif ringMode then
        ringSet(0, color:Lerp(WHITE, 0.25))
    end
    if mode == "arrow" then
        local ang = arrowAngleOf(a)
        if isUpdate and not kindChanged then
            etween(bnImage, 0.45, E_.Back, D_.Out, { Rotation = ang })
        else
            bnImage.Rotation = ang
        end
    end

    local acts = type(a.Actions) == "table" and a.Actions or {}
    local nAct = math.min(#acts, 3)
    local baseH = (hasProg and not ringMode) and 66 or 56
    local h = baseH + (nAct > 0 and 34 or 0)
    local textW = math.max(
        measureText(bnTitle.Text, bnTitle.TextSize, bnTitle.Font, 600).X,
        measureText(bnSub.Text, bnSub.TextSize, bnSub.Font, 600).X
    )
    local valueW = hasValue and (measureText(valueText, bnValue.TextSize, bnValue.Font, 400).X + 4) or 0
    local rightPad = hasValue and (valueW + 30) or 20
    local minW = nAct > 0 and (nAct * 84 + 28) or 210
    local maxW = math.max(80, math.min(360, viewportWidth() - 24))
    local w = math.clamp(math.floor(textW + 54 + rightPad), math.min(math.max(210, minW), maxW), maxW)
    bnTitle.Size = UDim2.new(1, -(54 + rightPad - 4), 0, 16)
    bnSub.Size = bnTitle.Size
    bnValue.Size = UDim2.fromOffset(math.max(valueW, 20), 24)
    if not bnSub.Visible then bnTitle.Position = UDim2.fromOffset(54, 20) else bnTitle.Position = UDim2.fromOffset(54, 11) end
    for i = 1, 3 do
        local b = bnActions[i]
        local def = acts[i]
        if i <= nAct and type(def) == "table" then
            local gap = 8
            local bw = math.floor((w - 28 - gap * (nAct - 1)) / nAct)
            local base = 0.88
            if def.Style == "Primary" then
                b.BackgroundColor3 = color
                b.TextColor3 = contrastColor(color)
                base = 0
            elseif def.Style == "Danger" then
                b.BackgroundColor3 = Color3.fromRGB(255, 69, 58)
                b.TextColor3 = WHITE
                base = 0
            else
                b.BackgroundColor3 = WHITE
                b.TextColor3 = WHITE
            end
            b.BackgroundTransparency = base
            bnActionBase[i] = base
            b.Position = UDim2.fromOffset(14 + (i - 1) * (bw + gap), baseH - 2)
            b.Size = UDim2.fromOffset(bw, 28)
            setActionContent(i, def, bw, b.TextColor3)
            b.Visible = true
            bnActionDef[i] = def
        else
            b.Visible = false
            bnActionDef[i] = nil
        end
    end
    islandHit.Visible = nAct == 0

    islandWidth = w
    reserveIsland(h)
    islandAppear(h)
    IS.state = "banner"
    local anim = containsOption(IslandAnimationOrder, a.Animation) and a.Animation or IslandAnimation
    if isUpdate and IslandOptions.Effects == "Full" then
        etween(islandFrame, 0.35, E_.Quint, D_.Out, { Size = UDim2.fromOffset(w, h), Position = islandDock(w) })
        etween(islandCorner, 0.35, E_.Quint, D_.Out, { CornerRadius = UDim.new(0, math.min(h / 2, 28)) })
    else
        islandMorph(w, h, anim)
    end
    showGroup(gBanner, anim == "Fade")

    if not isUpdate then
        if IslandOptions.Effects == "Full" and not a.Quiet then
            islandGlow(color)
            if style.ripple or a.Ripple == true then
                task.delay(0.12, function()
                    if IS.token == my then islandRipple(color, w, h, 1) end
                end)
            end
            if style.shake then islandShake(my) end
            if style.burst and a.Burst ~= false then
                task.delay(0.3, function()
                    if IS.token == my and IslandOptions.Effects == "Full" then islandBurst(color, style.burst, w, h) end
                end)
            end
            bnIconScale.Scale = 0.3
            task.delay(0.1, function()
                etween(bnIconScale, 0.45, E_.Back, D_.Out, { Scale = 1 })
            end)
            if wasBanner then softPop(1.025) end
        else
            bnIconScale.Scale = 1
        end
        local n = utf8.len(bnTitle.Text)
        local localeAtStart = l10n.code
        if IslandOptions.Effects == "Full" and n and n > 0 and n <= 40 and a.Typewriter ~= false then
            task.spawn(function()
                for i = 0, n do
                    if IS.token ~= my or l10n.code ~= localeAtStart or IslandOptions.Effects ~= "Full" then return end
                    bnTitle.MaxVisibleGraphemes = i
                    task.wait(0.018)
                end
                bnTitle.MaxVisibleGraphemes = -1
            end)
        end
        local dur = tonumber(a.Duration)
        if dur == nil then
            dur = style.dur or 3.5
            if nAct > 0 and dur > 0 then dur = math.max(dur, 6) end
        end
        if dur > 0 and dur ~= math.huge then
            task.delay(dur, function()
                if IS.token == my and IS.state == "banner" then IS.goIdle() end
            end)
        end
    end
end

local function copyOpts(o)
    local a = {}
    for k, v in pairs(o) do a[k] = v end
    a.Text = a.Text or a.Content or a.Subtitle
    return a
end

function IslandApi:Show(o)
    if not IslandEnabled then return end
    if type(o) ~= "table" then o = { Title = tostring(o) } end
    local a = copyOpts(o)
    if a.Duration == nil and a.Progress ~= nil then a.Duration = 0 end
    if CarIntro.choiceGate or IS.showBanner(a, false) == false then return end
    if a.Sound ~= false then sfx("notify") end
    return IslandApi
end
function IslandApi:Update(o)
    if type(o) ~= "table" then return end
    if IS.state ~= "banner" or not IS.activity then
        return IslandApi:Show(o)
    end
    local a = IS.activity
    if IS.pendingAsk and IS.pendingAsk.activity == a then
        if o.Kind ~= nil or o.Type ~= nil then return IslandApi:Show(o) end
        return IslandApi
    end
    local prevKind = islandKindName(a)
    for k, v in pairs(o) do a[k] = v end
    a.Text = o.Text or o.Content or o.Subtitle or a.Text
    local newKind = islandKindName(a)
    if newKind ~= prevKind and (o.Kind ~= nil or o.Type ~= nil) then
        if o.Duration == nil then a.Duration = nil end
        if o.Progress == nil and IslandKinds[newKind].dur ~= 0 then a.Progress = nil end
        IS.showBanner(a, false)
        return IslandApi
    end
    IS.showBanner(a, true)
    if tonumber(a.Progress) and a.Progress >= 1 and a.AutoHide ~= false and IslandKinds[newKind].dur == 0 and newKind ~= "Timer" then
        local t = IS.token
        task.delay(1.4, function()
            if IS.token == t and IS.state == "banner" then IS.goIdle() end
        end)
    end
    return IslandApi
end
function IslandApi:SetProgress(p, text)
    return IslandApi:Update({ Progress = p, Text = text })
end

function FB.islandNotice(o)
    if not IslandApi:Show(o) then return { Dismiss = function() end } end
    local activity = IS.activity
    return { Dismiss = function()
        if IS.activity == activity then IS.goIdle() end
    end }
end

local function finishWith(kind, title, text, duration, extra)
    local o = { Kind = kind, Title = title, Text = text, Duration = duration }
    if extra then for k, v in pairs(extra) do o[k] = v end end
    if IS.state == "banner" and IS.activity and not IS.pendingAsk then
        local cur = islandKindName(IS.activity)
        if IslandKinds[cur].dur == 0 then
            o.Progress = nil
            IS.activity.Progress = nil
            IS.activity.Value = nil
            IS.activity.Actions = nil
            return IslandApi:Update(o)
        end
    end
    return IslandApi:Show(o)
end
function IslandApi:Waiting(title, text) return IslandApi:Show({ Kind = "Waiting", Title = title or "Waiting...", Text = text }) end
function IslandApi:Working(title, text, progress) return IslandApi:Show({ Kind = "Working", Title = title or "Working...", Text = text, Progress = progress }) end
function IslandApi:Download(title, progress, text) return IslandApi:Show({ Kind = "Download", Title = title or "Downloading", Text = text, Progress = progress or 0 }) end
function IslandApi:Success(title, text, duration, extra) return finishWith("Success", title or "Success", text, duration, extra) end
function IslandApi:Failure(title, text, duration, extra) return finishWith("Failure", title or "Failed", text, duration, extra) end
function IslandApi:Warning(title, text, duration) return IslandApi:Show({ Kind = "Warning", Title = title or "Warning", Text = text, Duration = duration }) end
function IslandApi:Purchase(item, price, text, duration, extra)
    return finishWith("Purchase", item or "Purchase", text or "Purchase successful", duration, { Value = price })
end
function IslandApi:Navigate(instruction, distance, text, direction)
    return IslandApi:Show({ Kind = "Navigate", Title = instruction or "Continue", Value = distance, Text = text, Direction = direction or "Straight", Sound = false })
end
function IslandApi:SetDirection(instruction, distance, text, direction)
    return IslandApi:Update({ Title = instruction, Value = distance, Text = text, Direction = direction })
end
function IslandApi:Arrive(title, text)
    return IslandApi:Success(title or "You have arrived", text or "Destination reached", 3.2, { Burst = false })
end

function IslandApi:Timer(o)
    if not IslandEnabled or CarIntro.choiceGate or (IS.pendingAsk and IS.pendingAsk.exclusive) then return end
    if type(o) ~= "table" then o = { Duration = tonumber(o) } end
    local total = math.max(1, tonumber(o.Duration) or 60)
    local t = { total = total, endAt = os.clock() + total, paused = false, left = total, onFinish = o.OnFinish, title = o.Title or "Timer", lastSec = -1 }
    local actions
    if o.Controls ~= false then
        local pauseDef
        pauseDef = { Text = "Pause", Keep = true, Callback = function()
            if not IS.timer then return end
            if IS.timer.paused then
                IS.timer.endAt = os.clock() + IS.timer.left
                IS.timer.paused = false
                pauseDef.Text = "Pause"
            else
                IS.timer.left = math.max(0, IS.timer.endAt - os.clock())
                IS.timer.paused = true
                pauseDef.Text = "Resume"
            end
        end }
        actions = { pauseDef, { Text = "Stop", Callback = function() IS.timer = nil end } }
    end
    IS.showBanner({
        Kind = "Timer", Title = t.title, Text = o.Text, Value = fmtTime(total), Progress = 1, Duration = 0, Actions = actions, Color = o.Color,
    }, false)
    IS.timer = t
    if o.Sound ~= false then sfx("notify") end
    return IslandApi
end
function IslandApi:PauseTimer()
    local t = IS.timer
    if t and not t.paused then
        t.left = math.max(0, t.endAt - os.clock())
        t.paused = true
    end
end
function IslandApi:ResumeTimer()
    local t = IS.timer
    if t and t.paused then
        t.endAt = os.clock() + t.left
        t.paused = false
    end
end
function IslandApi:StopTimer()
    IS.timer = nil
    if IS.state == "banner" and IS.activity and islandKindName(IS.activity) == "Timer" then IS.goIdle() end
end
function IslandApi:GetTimerRemaining()
    local t = IS.timer
    if not t then return 0 end
    if t.paused then return t.left end
    return math.max(0, t.endAt - os.clock())
end

function IslandApi:Ask(o)
    if type(o) ~= "table" then o = { Title = tostring(o) } end
    if (CarIntro.choiceGate and not o.Exclusive) or (IS.pendingAsk and IS.pendingAsk.exclusive) then
        task.defer(function() if type(o.Callback) == "function" then pcall(o.Callback, false, "busy") end end)
        return { Answer = function() end }
    end
    local pending = { exclusive = o.Exclusive == true }
    local answered, dialog = false, nil
    local timeout = tonumber(o.Timeout) or 0
    if timeout ~= timeout or timeout == math.huge then timeout = 0 end
    local defaultAnswer = o.Default == true
    local title = o.Title or "Are you sure?"
    local body = o.Text or o.Content or o.Subtitle
    pending.finish = function(value, reason)
        if answered then return end
        answered = true
        local v = value == true
        if IS.pendingAsk == pending then
            IS.pendingAsk = nil
            IS.ask = nil
        end
        if dialog then dialog.Close() end
        task.defer(function()
            if type(o.Callback) == "function" then pcall(o.Callback, v, reason) end
            local cb = v and o.OnYes or (not v and o.OnNo)
            if type(cb) == "function" then pcall(cb, reason) end
        end)
    end
    local function answer(value, reason)
        pending.finish(value, reason or "answered")
        if pending.activity and IS.activity == pending.activity then IS.goIdle() end
    end
    local buttons = {
        { Text = o.No or "No", Style = "Secondary", Icon = "lucide-x", Callback = function() answer(false) end },
        { Text = o.Yes or "Yes", Style = o.YesStyle or "Primary", Icon = "lucide-check", Callback = function() answer(true) end },
    }
    if IS.pendingAsk then IS.pendingAsk.finish(false, "replaced") end
    if not IslandEnabled then
        IS.pendingAsk = pending
        dialog = CreateDialog({
            Title = title, Content = body or "", Type = "Confirm", Icon = o.Icon,
            Buttons = buttons, Dismissable = not pending.exclusive,
            OnClose = function() pending.finish(false, "dismissed") end,
        })
        if timeout > 0 then task.delay(timeout, function() answer(defaultAnswer, "timeout") end) end
        return { Answer = function(v, reason) answer(v, reason) end }
    end
    local a = {
        Kind = "Question", Title = title, Text = body, Icon = o.Icon, Color = o.Color,
        Animation = o.Animation, Duration = 0, Progress = timeout > 0 and 1 or nil, Typewriter = o.Typewriter,
        Actions = buttons, Quiet = pending.exclusive,
    }
    pending.activity = a
    IS.showBanner(a, false)
    IS.pendingAsk = pending
    IS.ask = timeout > 0 and { endAt = os.clock() + timeout, total = timeout, def = defaultAnswer, answer = answer } or nil
    if o.Sound ~= false then sfx("notify") end
    return { Answer = function(v, reason) answer(v, reason) end }
end
function IslandApi:Confirm(title, text, onYes, onNo)
    return IslandApi:Ask({ Title = title, Text = text, OnYes = onYes, OnNo = onNo })
end
function IslandApi:AskWait(o)
    local result, done = false, false
    local o2 = {}
    if type(o) == "table" then for k, v in pairs(o) do o2[k] = v end else o2.Title = tostring(o) end
    local userCb = o2.Callback
    o2.Callback = function(ans, reason)
        result, done = ans, true
        if type(userCb) == "function" then pcall(userCb, ans, reason) end
    end
    IslandApi:Ask(o2)
    while not done do task.wait(0.05) end
    return result
end

FB.cancelAsk = function()
    if IS.pendingAsk then IS.pendingAsk.finish(false, "destroyed") end
end

function IslandApi:Pulse(color) IS.pulse(color) end
function IslandApi:Bounce() IS.bounce() end
function IslandApi:Hide() IS.goIdle() end
-- Scoped ownership lets hub status coexist with native notifications and dialogs.
function IslandApi:IsShowing(owner)
    return IS.state == "banner" and IS.activity ~= nil and IS.activity.ActivityOwner == owner
end
function IslandApi:IsBusy()
    return IS.state == "banner" and IS.activity ~= nil
end
function IslandApi:Expand() IS.bounce() end
function IslandApi:Collapse() IS.goIdle() end
function IslandApi:SetIdleText(text)
    islandFrame:SetAttribute("IdleLabel", tostring(text))
end

local function SetIslandEnabled(v)
    IslandEnabled = v and true or false
    save("immediate")
    if IslandEnabled then IS.goIdle() else IS.hide() end
    if Config.OnIslandEnabledChanged then Config.OnIslandEnabledChanged(IslandEnabled) end
end
function IslandApi:GetOptions()
    return table.clone(IslandOptions)
end

function IslandApi:SetOptions(options)
    if type(options) ~= "table" then return self:GetOptions() end
    local oldEffects = IslandOptions.Effects
    loadIslandOptions(options)
    refreshIdleMarker()
    IS.nextIdlePop = os.clock() + 2.8
    etween(islandFrame, 0, E_.Linear, D_.Out, { Position = islandDock(islandWidth) })
    reserveIsland(islandHeight)
    if IslandOptions.Effects == "Off" then
        IS.pressInput, IS.pressStarted = nil, nil
        IS.scaleStamp = IS.scaleStamp + 1
        etween(islandScale, 0, E_.Linear, D_.Out, { Scale = 1 })
        bnTitle.MaxVisibleGraphemes = -1
    end
    if IS.state == "idle" then
        islandMorph(math.min(IslandOptions.IdleWidth, math.max(40, viewportWidth() - 24)), ISL_IDLE_H, "Glide")
    elseif IS.state == "banner" and oldEffects ~= IslandOptions.Effects then
        showGroup(gBanner)
    end
    save("intro")
    return self:GetOptions()
end

function IslandApi:ResetOptions()
    return self:SetOptions(islandDefaults)
end

local function SetIslandIdleBounce(v)
    IslandApi:SetOptions({ IdlePulse = v == true })
end
local function SetIslandAnimation(name)
    if not containsOption(IslandAnimationOrder, name) then return end
    IslandAnimation = name
    save("intro")
end
function IslandApi:SetAnimation(name) SetIslandAnimation(name) end


connect(islandHit.Activated, function()
    if IS.state == "banner" then
        local a = IS.activity
        local tok = IS.token
        if a and type(a.Callback) == "function" then pcall(a.Callback) end
        if IS.token == tok then IS.goIdle() end
    end
end)
connect(islandHit.InputBegan, function(input)
    if IS.state == "hidden" or IS.pressInput or not isPointer(input) then return end
    if IslandOptions.Effects == "Off" or IslandOptions.PressPercent == 0 then return end
    IS.pressInput = input
    IS.pressStarted = os.clock()
    local amount = IslandOptions.PressPercent / 100
    if IslandOptions.Effects == "Soft" then amount = math.min(amount, 0.03) end
    scaleUp(1 + amount)
end)
connect(UserInputService.InputEnded, function(input)
    local active = IS.pressInput
    if active and (input == active or (
        active.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == active.UserInputType
    )) then
        releasePress()
    end
end)
connect(UserInputService.WindowFocusReleased, releasePress)

local driverT = 0
local function timerStep()
    local t = IS.timer
    if not t or IS.state ~= "banner" then return end
    local left = t.paused and t.left or (t.endAt - os.clock())
    if left <= 0 then
        IS.timer = nil
        local title = t.title
        if type(t.onFinish) == "function" then pcall(t.onFinish) end
        IS.showBanner({
            Kind = "Warning", Title = title .. " finished", Text = "Time's up", Duration = 4, Ripple = true, Icon = "lucide-timer",
            Color = Color3.fromRGB(255, 159, 10),
        }, false)
        if IslandOptions.Effects == "Full" then islandShake(IS.token) end
        return
    end
    ringSet(left / t.total, (IS.color or Theme.Team):Lerp(WHITE, 0.25))
    local sec = math.ceil(left)
    if sec ~= t.lastSec then
        t.lastSec = sec
        bnValue.Text = fmtTime(left)
    end
end

connect(RunService.RenderStepped, function(dt)
    driverT = driverT + dt
    local state = IS.state
    if state == "idle" then
        if IslandOptions.IdlePulse and IslandOptions.Effects ~= "Off" and not IS.pressStarted and os.clock() >= IS.nextIdlePop then
            IS.bounce()
        end
    elseif state == "banner" then
        local style = IS.style
        if not style then return end
        local ask = IS.ask
        if ask then
            local left = ask.endAt - os.clock()
            if left <= 0 then
                ask.answer(ask.def, "timeout")
                return
            end
            bnBarFill.Size = UDim2.fromScale(left / ask.total, 1)
        end
        local mode = IS.mode or style.icon
        if mode == "spinner" and IslandOptions.Effects ~= "Off" then
            ringChase(driverT, (IS.color or Theme.Team):Lerp(WHITE, 0.3))
        elseif mode == "ring" and IS.timer then
            timerStep()
        end
    end
end)

if IslandEnabled then
    task.delay(0.6, function()
        if gui.Parent and IS.state == "hidden" and IslandEnabled and not CarIntro.choiceGate then IS.goIdle() end
    end)
end


FB.resumeIsland = function() if IS.state == "hidden" and IslandEnabled then IS.goIdle() end end
FB.Notify = Notify
FB.CreateDialog = CreateDialog
FB.Confirm = Confirm
FB.Prompt = Prompt
FB.SetNotifyPosition = SetNotifyPosition
FB.SetNotifyAnimation = SetNotifyAnimation
FB.localizeIsland = function()
    bnTitle.MaxVisibleGraphemes = -1
    if IS.state == "banner" and IS.activity then
        IS.showBanner(IS.activity, true)
        if IS.ask then
            bnBarFill.Size = UDim2.fromScale(math.clamp((IS.ask.endAt - os.clock()) / IS.ask.total, 0, 1), 1)
        end
    end
end
FB.SetIslandEnabled = SetIslandEnabled
FB.sfx = sfx
FB.SetIslandAnimation = SetIslandAnimation
FB.IslandPulse = function(color) IS.pulse(color) end
FB.SetIslandIdleBounce = SetIslandIdleBounce
FB.IslandIdleBounceEnabled = function() return IslandOptions.IdlePulse end
FB.IslandState = function() return IS.state end
end
FB.init()

AS.init = function()
    local interval = math.clamp(tonumber(Config.AutoSaveInterval) or 15, 3, 600)
    local DEBOUNCE, MAXWAIT = 0.65, 3
    local mode = Config.AutoSaveIndicator
    if mode == false then
        mode = "None"
    elseif mode ~= "Banner" and mode ~= "None" then
        mode = "Pulse"
    end
    local token, pendingSince = 0, nil
    local introDirty = false
    local lastFail = -1000
    AS.dirty = false
    AS.suspended = false
    AS.lastSaved = nil

    local function indicate(status, manual)
        if status == "saved" then
            if manual or mode == "Banner" then
                if IslandEnabled and FB.IslandState() ~= "banner" then
                    FB.Island:Show({ Title = "Config saved", Text = os.date("%H:%M:%S"), Type = "Success", Duration = 1.8, Sound = false, Burst = false })
                else
                    FB.Notify({ Title = "Config saved", Content = os.date("%H:%M:%S"), Type = "Success", Duration = 2 })
                end
            elseif mode == "Pulse" and IslandEnabled then
                FB.IslandPulse(Color3.fromRGB(72, 199, 116))
            end
        elseif status == "unchanged" and manual then
            FB.Notify({ Title = "Config", Content = "Already up to date.", Type = "Info", Duration = 2 })
        elseif status == "disabled" and manual then
            FB.Notify({ Title = "Config", Content = AS.suspended and "Saving is paused after a reset. Re-run the script." or "Session saving is unavailable.", Type = "Warning", Duration = 4 })
        elseif status == "failed" and os.clock() - lastFail > 60 then
            lastFail = os.clock()
            FB.Notify({ Title = "Save failed", Content = "Could not save the session configuration.", Type = "Error", Duration = 5 })
        end
    end

    local function flush(reason, manual, syncCarChoice)
        if AS.suspended then
            if manual then indicate("disabled", true) end
            return "disabled"
        end
        pendingSince = nil
        persistTheme()
        local status = SaveConfig(main, manual == true, syncCarChoice)
        if status == "saved" or status == "unchanged" then
            AS.dirty, introDirty = false, false
            if status == "saved" then AS.lastSaved = os.time() end
        end
        if reason ~= "destroy" then indicate(status, manual) end
        return status
    end

    AS.markDirty = function(intro)
        if AS.suspended then return end
        AS.dirty = true
        introDirty = introDirty or intro == true
        if not AS.enabled and not introDirty then return end
        local now = os.clock()
        pendingSince = pendingSince or now
        token = token + 1
        local my = token
        local wait_ = math.max(0.05, math.min(introDirty and 0.25 or DEBOUNCE, MAXWAIT - (now - pendingSince)))
        task.delay(wait_, function()
            if token == my and AS.dirty and (AS.enabled or introDirty) and gui.Parent then flush("debounce") end
        end)
    end
    AS.flushNow = function(reason)
        if AS.enabled or introDirty then flush(reason) end
    end
    AS.saveChange = function(syncCarChoice)
        introDirty = true
        return flush("change", false, syncCarChoice)
    end
    AS.saveNow = function() return flush("manual", true) end
    AS.setEnabled = function(v)
        AS.enabled = v and true or false
        persistTheme()
        if not AS.suspended then SaveConfig(main) end
        FB.Notify({
            Title = "Auto Save", Content = AS.enabled and "Enabled. Changes are saved automatically." or "Disabled. Use Save Now to save manually.",
            Type = AS.enabled and "Success" or "Warning", Duration = 2.5,
        })
    end
    AS.reset = function()
        introDirty = false
        DeleteConfigFiles()
        AS.suspended = true
        FB.Notify({ Title = "Config reset", Content = "Settings reset. Reopen the menu to use defaults.", Type = "Success", Duration = 6, Island = true })
    end

    task.spawn(function()
        while gui.Parent do
            task.wait(interval)
            if gui.Parent and AS.enabled and not AS.suspended then flush("interval") end
        end
    end)
    connect(main:GetPropertyChangedSignal("Visible"), function()
        if not main.Visible then AS.flushNow("hide") end
    end)
    pcall(function() connect(UserInputService.WindowFocusReleased, function() AS.flushNow("blur") end) end)
    pcall(function()
        connect(Players.PlayerRemoving, function(plr)
            if plr == LocalPlayer then AS.flushNow("destroy") end
        end)
    end)
    pcall(function() connect(LocalPlayer.OnTeleport, function() AS.flushNow("destroy") end) end)

    if loadedFromBackup then
        task.delay(1.2, function()
            FB.Notify({ Title = "Config restored", Content = "The main config was unreadable. Loaded the backup instead.", Type = "Warning", Duration = 6, Island = true })
        end)
    end
end
AS.init()

local SettingsState = { open = false }
local ToggleSettingsVisibility = function() end
local OpenSettingsFn = function() end
local CloseSettingsFn = function() end
gearBtn.MouseButton1Click:Connect(function()
    ToggleSettingsVisibility()
end)

local pageAnimationStates = {}

local SCRAMBLE_GLYPHS = {
    "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M",
    "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z",
    "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "+", "-", "=", "/", "\\", "<", ">", "#", "$", "%", "*"
}

local function splitTextCharacters(value)
    local characters = {}
    local ok = pcall(function()
        if utf8 and utf8.graphemes then
            for first, last in utf8.graphemes(value) do
                table.insert(characters, string.sub(value, first, last))
            end
        else
            for _, codepoint in utf8.codes(value) do
                table.insert(characters, utf8.char(codepoint))
            end
        end
    end)
    if not ok or #characters == 0 then
        return { value }
    end
    return characters
end

local function scramblePageText(entry, state, page)
    local instance = entry.instance
    if not instance or not instance.Parent then return end

    entry.target = instance.Text
    local characters = splitTextCharacters(entry.target)
    if #characters == 0 or entry.target:match("^%s*$") then return end

    local duration = math.clamp(#characters * 0.022, 0.18, 0.42)
    local started = os.clock()
    while os.clock() - started < duration do
        if pageAnimationStates[page] ~= state or state.cancelled or not page.Visible or not instance.Parent then
            return
        end

        local currentText = instance.Text
        if entry.lastRendered == nil or currentText ~= entry.lastRendered then
            entry.target = currentText
            characters = splitTextCharacters(entry.target)
            duration = math.clamp(#characters * 0.022, 0.18, 0.42)
        end

        local progress = math.clamp((os.clock() - started) / duration, 0, 1)
        local lockedCount = math.floor(progress * #characters)
        local output = {}
        for index, character in ipairs(characters) do
            if index <= lockedCount or character:match("^%s+$") then
                output[index] = character
            else
                output[index] = SCRAMBLE_GLYPHS[math.random(1, #SCRAMBLE_GLYPHS)]
            end
        end

        local rendered = table.concat(output)
        entry.lastRendered = rendered
        instance.Text = rendered
        task.wait(0.035)
    end

    if instance.Parent and entry.lastRendered ~= nil and instance.Text == entry.lastRendered then
        instance.Text = entry.target
    end
    entry.lastRendered = nil
end

local function getFadeProperties(instance)
    local props = {}
    if instance:IsA("GuiObject") then
        props.BackgroundTransparency = instance.BackgroundTransparency
    end
    if instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
        props.TextTransparency = instance.TextTransparency
        props.TextStrokeTransparency = instance.TextStrokeTransparency
    end
    if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
        props.ImageTransparency = instance.ImageTransparency
    end
    if instance:IsA("ScrollingFrame") then
        props.ScrollBarImageTransparency = instance.ScrollBarImageTransparency
    end
    if instance:IsA("UIStroke") then
        props.Transparency = instance.Transparency
    end
    return props
end

local function cancelPageAnimation(page)
    local state = pageAnimationStates[page]
    if not state then return end
    state.cancelled = true
    for _, tween in ipairs(state.tweens) do
        pcall(function() tween:Cancel() end)
    end
    for _, entry in ipairs(state.textEntries or {}) do
        if entry.instance and entry.instance.Parent and entry.lastRendered ~= nil and entry.instance.Text == entry.lastRendered then
            pcall(function()
                entry.instance.Text = entry.target
            end)
        end
        entry.lastRendered = nil
    end
    for _, original in ipairs(state.originals) do
        if original.instance and original.instance.Parent then
            pcall(function()
                original.instance[original.property] = original.value
            end)
        end
    end
    if state.basePosition and page.Parent then
        pcall(function() page.Position = state.basePosition end)
    end
    if state.scaleObject and state.scaleObject.Parent then
        state.scaleObject:Destroy()
    end
    pageAnimationStates[page] = nil
end

local PAGE_POP_SCALE = 0.86

local function AnimatePageIn(page)
    if not page then return end
    cancelPageAnimation(page)

    local basePos = page:GetAttribute("BasePosition")
    if not basePos then
        basePos = page.Position
        page:SetAttribute("BasePosition", basePos)
    end

    do
        local style = PageAnimation
        page.Position = basePos
        if style == "None" then
            return
        end

        local width = math.max(page.AbsoluteSize.X, 1)
        local height = math.max(page.AbsoluteSize.Y, 1)
        local startPosition = basePos
        if style == "Slide Left" then
            startPosition = offsetUDim2(basePos, width * 0.075, 0)
        elseif style == "Slide Right" then
            startPosition = offsetUDim2(basePos, -width * 0.075, 0)
        elseif style == "Slide Up" then
            startPosition = offsetUDim2(basePos, 0, height * 0.075)
        elseif style == "Slide Down" then
            startPosition = offsetUDim2(basePos, 0, -height * 0.075)
        elseif style == "Cascade" then
            startPosition = offsetUDim2(basePos, -width * 0.05, 0)
        elseif style == "Glitch" then
            startPosition = offsetUDim2(basePos, -14, 2)
        elseif style == "Pop" then
            local ui = (mainUIScale and mainUIScale.Scale) or 1
            startPosition = offsetUDim2(basePos, (width / ui) * (1 - PAGE_POP_SCALE) / 2, (height / ui) * (1 - PAGE_POP_SCALE) / 2)
        end

        local state = { tweens = {}, originals = {}, cancelled = false, basePosition = basePos, textEntries = {} }
        pageAnimationStates[page] = state
        local scaleTween
        if style == "Zoom" or style == "Pop" then
            local scaleObject = Instance.new("UIScale")
            scaleObject.Name = "NierPageTransitionScale"
            scaleObject.Scale = style == "Pop" and PAGE_POP_SCALE or 0.90
            scaleObject.Parent = page
            state.scaleObject = scaleObject
            scaleTween = TweenService:Create(scaleObject, TweenInfo.new(0.30, style == "Pop" and Enum.EasingStyle.Back or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 })
            table.insert(state.tweens, scaleTween)
            scaleTween:Play()
        end

        page.Position = startPosition
        local moveTween = TweenService:Create(page, TweenInfo.new(style == "Glitch" and 0.24 or 0.28, style == "Pop" and Enum.EasingStyle.Back or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = basePos })
        table.insert(state.tweens, moveTween)
        moveTween:Play()
        if style == "Glitch" then
            task.delay(0.045, function()
                if pageAnimationStates[page] == state and not state.cancelled and page.Visible then
                    local jitter = TweenService:Create(page, TweenInfo.new(0.045, Enum.EasingStyle.Linear), { Position = offsetUDim2(basePos, 8, -1) })
                    table.insert(state.tweens, jitter)
                    jitter:Play()
                end
            end)
            task.delay(0.10, function()
                if pageAnimationStates[page] == state and not state.cancelled and page.Visible then
                    local settle = TweenService:Create(page, TweenInfo.new(0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = basePos })
                    table.insert(state.tweens, settle)
                    settle:Play()
                end
            end)
        end

        local items = {}
        for _, child in ipairs(page:GetChildren()) do
            if child:IsA("GuiObject") and child ~= state.scaleObject then
                table.insert(items, child)
            end
        end
        table.sort(items, function(a, b)
            if a.LayoutOrder == b.LayoutOrder then
                return a.AbsolutePosition.Y < b.AbsolutePosition.Y
            end
            return a.LayoutOrder < b.LayoutOrder
        end)

        local itemTargets = {}
        local itemTextTargets = {}
        for _, item in ipairs(items) do
            local targets = {}
            local textTargets = {}
            local objects = { item }
            for _, descendant in ipairs(item:GetDescendants()) do
                table.insert(objects, descendant)
            end
            for _, object in ipairs(objects) do
                local canFade = (object:IsA("GuiObject") and object.Visible) or (object:IsA("UIStroke") and object.Enabled)
                if canFade then
                    for property, originalValue in pairs(getFadeProperties(object)) do
                        if type(originalValue) == "number" and originalValue < 0.999 then
                            local target = { instance = object, property = property, value = originalValue }
                            table.insert(state.originals, target)
                            table.insert(targets, target)
                            pcall(function() object[property] = 1 end)
                        end
                    end
                end
                if style == "Glitch" and (object:IsA("TextLabel") or object:IsA("TextButton")) and object.Visible and object.Text ~= "" and not object.RichText then
                    local textEntry = { instance = object, target = object.Text, lastRendered = nil }
                    table.insert(textTargets, textEntry)
                    table.insert(state.textEntries, textEntry)
                end
            end
            table.insert(itemTargets, targets)
            table.insert(itemTextTargets, textTargets)
        end

        local stagger = style == "Cascade" and 0.045 or 0.018
        local fadeInfo = TweenInfo.new(style == "Glitch" and 0.18 or 0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        for index, item in ipairs(items) do
            local targets = itemTargets[index]
            local textTargets = itemTextTargets[index]
            task.delay((style == "Fade" and 0 or (index - 1) * stagger), function()
                if pageAnimationStates[page] ~= state or state.cancelled or not page.Visible then
                    return
                end
                for _, target in ipairs(targets) do
                    if target.instance and target.instance.Parent then
                        local tween = TweenService:Create(target.instance, fadeInfo, { [target.property] = target.value })
                        table.insert(state.tweens, tween)
                        tween:Play()
                    end
                end
                for _, entry in ipairs(textTargets) do
                    task.spawn(scramblePageText, entry, state, page)
                end
            end)
        end

        task.delay(math.max(#items - 1, 0) * stagger + 0.65, function()
            if pageAnimationStates[page] == state then
                pageAnimationStates[page] = nil
                if state.scaleObject and state.scaleObject.Parent then state.scaleObject:Destroy() end
            end
        end)
        return
    end
end

local WindowElements = { Gui = gui }
function WindowElements:SetBlackout(on)
    blackout.Visible = on == true
end
function WindowElements:IsOpen()
    return main.Visible and desiredWindowOpen ~= false
end

function WindowElements:OpenSettings() OpenSettingsFn() end
function WindowElements:CloseSettings() CloseSettingsFn() end
function WindowElements:ToggleSettings() ToggleSettingsVisibility() end

function WindowElements:CreateCategory(CategoryName, IconName, Hidden)
    local CategoryElements = {}

    local btn = new("TextButton", {
        Name = CategoryName,
        Size = UDim2.new(1, 0, 0, 25),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        Visible = not Hidden,
    }, Sidebar)
btn:SetAttribute("CategorySelected", false)

local tabFill = new("Frame", {
    Name = "Fill",
    Size = UDim2.new(1, -16, 1, 0),
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ZIndex = 1,
}, btn)
bind(tabFill, "BackgroundColor3", "Row")
local tabWipe = new("Frame", { Name = "Wipe", Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0 }, tabFill)
bind(tabWipe, "BackgroundColor3", "Accent")
local selLineTop = new("Frame", {
    Position = UDim2.new(0, 0, 0, -3), Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0, Visible = false,
}, btn)
local selLineBot = new("Frame", {
    Position = UDim2.new(0, 0, 1, 2), Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0, Visible = false,
}, btn)
bind(selLineTop, "BackgroundColor3", "Accent")
bind(selLineBot, "BackgroundColor3", "Accent")

local catAsset = resolveIcon(IconName)
local catMarker
if catAsset then
    catMarker = new("ImageLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 5, 0.5, -8),
        Size = UDim2.fromOffset(16, 16),
        Image = catAsset,
        ZIndex = 2,
    }, btn)
else
    catMarker = new("Frame", {
        Position = UDim2.new(0, 6, 0.5, -6),
        Size = UDim2.fromOffset(12, 12),
        BorderSizePixel = 0,
        ZIndex = 2,
    }, btn)
end
local catLabel = new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0, catAsset and 28 or 25, 0, 0),
    Size = UDim2.new(1, -(catAsset and 44 or 41), 1, 0),
    Text = CategoryName,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    ZIndex = 2,
}, btn)
bindFont(catLabel, 13, false)

local catHover = false
local function catLook(animate)
    local selected = btn:GetAttribute("CategorySelected") == true
    local dur = animate and 0.16 or 0
    local lit = selected or catHover
    tw(tabFill, dur, { Size = selected and UDim2.new(1, 0, 1, 0) or UDim2.new(1, -16, 1, 0) })
    tw(tabWipe, dur, { Size = lit and UDim2.new(1, 0, 1, 0) or UDim2.new(0, 0, 1, 0) })
    selLineTop.Visible = selected
    selLineBot.Visible = selected
    tw(catLabel, dur, { TextColor3 = lit and Theme.Cream or Theme.Ink })
    local markCol = lit and Theme.Cream or Theme.Accent
    if catAsset then
        catMarker.ImageColor3 = markCol
    else
        catMarker.BackgroundColor3 = markCol
    end
end
btn.MouseEnter:Connect(function() catHover = true; catLook(true) end)
btn.MouseLeave:Connect(function() catHover = false; catLook(true) end)
btn:GetAttributeChangedSignal("CategorySelected"):Connect(function() catLook(true) end)
table.insert(lookers, { row = btn, fn = catLook })
catLook(false)

local CategoryPage = new("ScrollingFrame", {
    Name = CategoryName .. "Page",
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Size = UDim2.fromScale(1, 1),
    ScrollBarThickness = 0,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    Visible = false,
}, ContentContainer)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 7) }, CategoryPage)
new("UIPadding", {
    PaddingLeft = UDim.new(0, 22), PaddingRight = UDim.new(0, 40),
    PaddingTop = UDim.new(0, 16), PaddingBottom = UDim.new(0, 14),
}, CategoryPage)

local heading = new("Frame", {
    Name = "Heading",
    BackgroundTransparency = 1,
    Size = UDim2.new(1, 0, 0, 36),
    LayoutOrder = 0,
}, CategoryPage)
local headShadow = new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(-9, 2),
    Size = UDim2.new(1, 11, 1, 0),
    Text = CategoryName,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTransparency = 0.5,
}, heading)
bindFont(headShadow, 24, false)
bind(headShadow, "TextColor3", function(t)
    return t.Line:Lerp(t.Ink, 0.15)
end)
local headLabel = new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(-11, 0),
    Size = UDim2.new(1, 11, 1, 0),
    Text = CategoryName,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 2,
}, heading)
bindFont(headLabel, 24, false)
bind(headLabel, "TextColor3", "Ink")

local railThumb = new("Frame", {
    Name = CategoryName .. "Thumb",
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 6,
}, rail)
bind(railThumb, "BackgroundColor3", "Accent")
local function syncThumb()
    local canvas, view = CategoryPage.AbsoluteCanvasSize.Y, CategoryPage.AbsoluteWindowSize.Y
    if not CategoryPage.Visible or canvas <= view + 1 then
        railThumb.Visible = false
        return
    end
    local h = math.clamp(view / canvas, 0.1, 1)
    local maxScroll = math.max(canvas - view, 1)
    local y = math.clamp(CategoryPage.CanvasPosition.Y / maxScroll, 0, 1) * (1 - h)
    railThumb.Size = UDim2.new(1, -4, h, 0)
    railThumb.Position = UDim2.new(0, 2, y, 0)
    railThumb.Visible = true
end
CategoryPage:GetPropertyChangedSignal("CanvasPosition"):Connect(syncThumb)
CategoryPage:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(syncThumb)
CategoryPage:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(syncThumb)
CategoryPage:GetPropertyChangedSignal("Visible"):Connect(syncThumb)

local order, rowGroup = 0, nil
local groupOrders = {}
function CategoryElements:SetRowGroup(group)
    rowGroup = tonumber(group)
end
local function nextOrder()
    if rowGroup then
        local n = (groupOrders[rowGroup] or 0) + 1
        groupOrders[rowGroup] = n
        return rowGroup * 10000 + n
    end
    order += 1
    return order
end

local function SelectTab()
    if CategoryPage.Visible and btn:GetAttribute("CategorySelected") == true then return end
    SettingsState.open = false
    for _, page in ipairs(ContentContainer:GetChildren()) do
        if page:IsA("ScrollingFrame") then
            cancelPageAnimation(page)
            page.Visible = false
        end
    end
    for _, b in ipairs(Sidebar:GetChildren()) do
        if b:IsA("TextButton") then
            b:SetAttribute("CategorySelected", false)
        end
    end
    CategoryPage.Visible = true
    AnimatePageIn(CategoryPage)
    btn:SetAttribute("CategorySelected", true)
    CarIntro.onTabChanged()
end
if not Hidden then
    btn.MouseButton1Click:Connect(SelectTab)
    if isFirstTab then
        SelectTab()
        isFirstTab = false
    end
end

function CategoryElements:Open()
    SelectTab()
    SetWindowOpen(true)
end
function CategoryElements:IsOpen()
    return CategoryPage.Visible and main.Visible and desiredWindowOpen ~= false
end
function CategoryElements:Close()
    if CategoryPage.Visible then SetWindowOpen(false) end
end
function CategoryElements:ClearRows()
    for _, child in ipairs(CategoryPage:GetChildren()) do
        if not (child:IsA("UIListLayout") or child:IsA("UIPadding") or child.Name == "Heading") then
            child:Destroy()
        end
    end
    order, rowGroup = 0, nil
    groupOrders = {}
end

local function newRow(className, height)
    local row = new(className, {
        Size = UDim2.new(1, 0, 0, height or 28),
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(),
    }, CategoryPage)
if className == "TextButton" then
    row.AutoButtonColor = false
    row.Text = ""
end
bind(row, "BackgroundColor3", "Row")
bindGlass(row)
return row
end

local function addMarker(parent, iconName)
    local asset = resolveIcon(iconName)
    if asset then
        local img = new("ImageLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 7, 0.5, -8),
            Size = UDim2.fromOffset(16, 16),
            Image = asset,
        }, parent)
    return img, true
end
local sq = new("Frame", {
    Position = UDim2.new(0, 7, 0.5, -6),
    Size = UDim2.fromOffset(12, 12),
    BorderSizePixel = 0,
}, parent)
local st = new("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, sq)
bind(st, "Color", "Accent")
return sq, false
end

local function addLabel(parent, text, x, scale, reserve)
    x = x - 6
    local l = new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, x, 0, 0),
        Size = UDim2.new(scale or 1, -(x + 10 + (reserve or 0)), 1, 0),
        Text = text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, parent)
bindFont(l, 13, false)
return l
end

local function hoverable(o)
    local state = { hover = false }
    local fullSize = o.wipeHeight and UDim2.new(1, 0, 0, o.wipeHeight) or UDim2.new(1, 0, 1, 0)
    local emptySize = o.wipeHeight and UDim2.new(0, 0, 0, o.wipeHeight) or UDim2.new(0, 0, 1, 0)

    local wipe = new("Frame", {
        Name = "Wipe",
        BorderSizePixel = 0,
        ZIndex = 0,
        Size = emptySize,
    }, o.row)
bind(wipe, "BackgroundColor3", "Accent")
new("UIGradient", {
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.8, 0),
        NumberSequenceKeypoint.new(1, 0.55),
    }),
}, wipe)

local dia, tail
if not o.noDiamond then
    dia = new("Frame", {
        Position = UDim2.new(0, -15, 0.5, -3),
        Size = UDim2.fromOffset(6, 6),
        Rotation = 45,
        BorderSizePixel = 0,
        Visible = false,
    }, o.row)
tail = new("Frame", {
    Position = UDim2.new(0, -21, 0.5, 0),
    Size = UDim2.fromOffset(5, 1),
    BorderSizePixel = 0,
    Visible = false,
}, o.row)
local function markColor(t)
    return t.Line:Lerp(t.Accent, 0.55)
end
bind(dia, "BackgroundColor3", markColor)
bind(tail, "BackgroundColor3", markColor)
end

local function look(animate)
    local h = state.hover
    local dur = animate and 0.14 or 0
    tw(wipe, dur, { Size = h and fullSize or emptySize })
    for _, l in ipairs(o.labels) do
        tw(l, dur, { TextColor3 = h and Theme.Cream or (o.color or Theme.Ink) })
    end
    local active = o.active and o.active() or false
    if o.hasIcon then
        o.marker.ImageColor3 = h and Theme.Cream or Theme.Accent
    else
        o.marker.BackgroundColor3 = (h or active) and Theme.Cream or Theme.Accent
    end
    if dia then
        dia.Visible = h
        tail.Visible = h
    end
end
local target = o.target or o.row
target.MouseEnter:Connect(function() state.hover = true; look(true) end)
target.MouseLeave:Connect(function() state.hover = false; look(true) end)
table.insert(lookers, { row = o.row, fn = look })
look(false)
return state, look, wipe
end

local function inputBox(row, placeholder, text, width)
    local bg = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(width or 150, 20),
        BorderSizePixel = 0,
    }, row)
bind(bg, "BackgroundColor3", inputColor)
local st = new("UIStroke", { Thickness = 1 }, bg)
bind(st, "Color", "Line")
local tb = new("TextBox", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(6, 0),
    Size = UDim2.new(1, -12, 1, 0),
    PlaceholderText = placeholder or "",
    Text = text or "",
    ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, bg)
bindFont(tb, 12, false)
bind(tb, "TextColor3", "Ink")
bind(tb, "PlaceholderColor3", dimInk)
return tb
end

function CategoryElements:CreateLabel(Text, IconName, TextColor, Role)
    if typeof(IconName) == "Color3" then
        TextColor = IconName
        IconName = nil
    end
    local data = Role == "Data"
    local section = Role == "Section"
    local holder = new("Frame", {
        Name = data and "DataLabel" or (section and "SectionLabel" or "Label"),
        BackgroundTransparency = data and 0 or 1,
        Size = UDim2.new(1, 0, 0, data and 28 or 26),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = nextOrder(),
        BorderSizePixel = 0,
    }, CategoryPage)
    if data then bind(holder, "BackgroundColor3", "Row"); bindGlass(holder) end
    new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 5) }, holder)
    local x = data and 8 or 0
    local asset = resolveIcon(IconName)
    if asset then
        local img = new("ImageLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.new(0, x, 0, 1),
            Size = UDim2.fromOffset(16, 16), Image = asset,
        }, holder)
        bind(img, "ImageColor3", "Accent")
        x = x + 22
    end
    local l = new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(x, 0),
        Size = UDim2.new(1, -x-8, 0, 18),
        AutomaticSize = Enum.AutomaticSize.Y,
        Text = tostring(Text or ""),
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextTruncate = Enum.TextTruncate.None,
    }, holder)
    bindFont(l, data and 12 or 14, not data)
    if TextColor then
        l.TextColor3 = TextColor
    else
        bind(l, "TextColor3", data and "Ink" or "Accent")
    end
    return l
end
function CategoryElements:CreateSectionHeading(text, icon)
    return self:CreateLabel(text, icon, nil, "Section")
end
function CategoryElements:CreateDataLabel(text, icon)
    return self:CreateLabel(text, icon, nil, "Data")
end

function CategoryElements:CreateDescription(text)
    local holder = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder(),
        Name = "Description",
    }, CategoryPage)
    local label = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, Text = text,
    }, holder)
    bindFont(label, 11, false)
    bind(label, "TextColor3", dimInk)
    return holder
end

function CategoryElements:CreateButton(ButtonText, IconName, TextColor, Callback)
    if type(IconName) == "function" then
        Callback = IconName; IconName = nil; TextColor = nil
    end
    if typeof(IconName) == "Color3" then
        Callback = TextColor; TextColor = IconName; IconName = nil
    end
    if type(TextColor) == "function" then
        Callback = TextColor; TextColor = nil
    end

    local row = newRow("TextButton")
    local marker, hasIcon = addMarker(row, IconName)
    local lbl = addLabel(row, ButtonText, hasIcon and 32 or 30)
    local state, look, wipe = hoverable({
        row = row, marker = marker, hasIcon = hasIcon, labels = { lbl }, color = TextColor,
    })

row.MouseButton1Click:Connect(function()
    wipe.BackgroundColor3 = Theme.Accent:Lerp(Theme.Cream, 0.35)
    task.delay(0.1, function()
        if not row.Parent then return end
        wipe.BackgroundColor3 = Theme.Accent
        if UserInputService.TouchEnabled then
            state.hover = false
        end
        look(true)
    end)
    if Callback then
        task.spawn(Callback)
    end
end)

return {
    Row = row, Label = lbl,
    SetText = function(t) if row.Parent then l10n.set(lbl, "Text", tostring(t)) end end,
    Destroy = function() if row.Parent then row:Destroy() end end,
}
end

function CategoryElements:CreateTextbox(TextboxText, IconName, Placeholder, Flag, Callback)
    if type(Flag) == "function" then
        Callback = Flag; Flag = nil
    end
    local restored = nil
    if Flag and SavedFlags[Flag] ~= nil then
        restored = SavedFlags[Flag]
    end

    local row = newRow("Frame")
    local marker, hasIcon = addMarker(row, IconName)
    local lbl = addLabel(row, TextboxText, hasIcon and 32 or 30, 1, 158)
    bind(lbl, "TextColor3", "Ink")
    if hasIcon then bind(marker, "ImageColor3", "Accent") else bind(marker, "BackgroundColor3", "Accent") end

    local tb = inputBox(row, Placeholder, restored or "")
    if Flag then
        Flags[Flag] = { Type = "Textbox", Value = tb.Text }
    end
    tb.FocusLost:Connect(function()
        if Flag then
            Flags[Flag].Value = tb.Text
            save()
        end
        if Callback then
            Callback(tb.Text)
        end
    end)
    local api = {
        Set = function(v, silent)
            tb.Text = tostring(v or "")
            if Flag then Flags[Flag].Value = tb.Text end
            if not silent and Callback then Callback(tb.Text) end
        end,
        Get = function() return tb.Text end,
        SetText = function(v) l10n.set(lbl, "Text", tostring(v)) end,
        SetPlaceholder = function(v) l10n.set(tb, "PlaceholderText", tostring(v)) end,
    }
    if Flag then Flags[Flag].Set = api.Set end
    return api
end

function CategoryElements:CreateNumberTextbox(LabelText, IconName, DefaultNumber, Flag, Callback)
    if type(Flag) == "function" then
        Callback = Flag; Flag = nil
    end
    if Flag and SavedFlags[Flag] ~= nil then
        DefaultNumber = SavedFlags[Flag]
    end

    local row = newRow("Frame")
    local marker, hasIcon = addMarker(row, IconName)
    local lbl = addLabel(row, LabelText, hasIcon and 32 or 30, 1, 158)
    bind(lbl, "TextColor3", "Ink")
    if hasIcon then bind(marker, "ImageColor3", "Accent") else bind(marker, "BackgroundColor3", "Accent") end

    local tb = inputBox(row, tostring(DefaultNumber or ""), DefaultNumber and tostring(DefaultNumber) or "")
    if Flag then
        Flags[Flag] = { Type = "NumberTextbox", Value = tonumber(tb.Text) }
    end
    tb.FocusLost:Connect(function()
        local n = tonumber(tb.Text)
        if Flag then
            Flags[Flag].Value = n
            save()
        end
        if Callback then
            Callback(n)
        end
    end)
    local api = {
        Set = function(value, silent)
            local n = tonumber(value)
            tb.Text = n and tostring(n) or ""
            if Flag then Flags[Flag].Value = n end
            if not silent and Callback then Callback(n) end
        end,
        Get = function() return tonumber(tb.Text) end,
        SetText = function(v) l10n.set(lbl, "Text", tostring(v)) end,
    }
    if Flag then Flags[Flag].Set = api.Set end
    return api
end

function CategoryElements:CreateSearchBar(Placeholder, IconName, Callback)
    if type(IconName) == "function" then
        Callback = IconName; IconName = nil
    end
    IconName = IconName or "lucide-search"

    local row = newRow("Frame")
    local img = new("ImageLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 8, 0.5, -8),
        Size = UDim2.fromOffset(16, 16),
        Image = resolveIcon(IconName) or "",
    }, row)
bind(img, "ImageColor3", "Accent")
local tb = new("TextBox", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(32, 0),
    Size = UDim2.new(1, -42, 1, 0),
    PlaceholderText = Placeholder or "Search",
    Text = "",
    ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, row)
bindFont(tb, 13, false)
bind(tb, "TextColor3", "Ink")
bind(tb, "PlaceholderColor3", dimInk)
tb:GetPropertyChangedSignal("Text"):Connect(function()
    if Callback then
        Callback(tb.Text)
    end
end)
end

function CategoryElements:CreateToggle(ToggleText, IconName, DefaultState, Flag, Callback, SkipInitialCallback)
    if type(IconName) == "boolean" then
        Callback = Flag; Flag = DefaultState; DefaultState = IconName; IconName = nil
    end
    if type(Flag) == "function" then
        Callback = Flag; Flag = nil
    end
    if Flag and SavedFlags[Flag] ~= nil then
        DefaultState = SavedFlags[Flag]
    end
    local current = DefaultState == true
    if Flag then
        Flags[Flag] = { Type = "Toggle", Value = current }
    end

    local row = newRow("TextButton")
    local marker, hasIcon = addMarker(row, IconName)
    local lbl = addLabel(row, ToggleText, hasIcon and 32 or 30, 1, 44)
    local val = new("TextLabel", {
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -10, 0.5, 0),
        Size = UDim2.fromOffset(40, 20),
        TextXAlignment = Enum.TextXAlignment.Right,
    }, row)
bindFont(val, 11, true)
local _, look = hoverable({
    row = row, marker = marker, hasIcon = hasIcon, labels = { lbl, val },
    active = function() return current end,
})

local function apply(fire)
    l10n.set(val, "Text", current and "ON" or "OFF")
    look(true)
    if fire and Callback then
        task.spawn(Callback, current)
    end
end
apply(not SkipInitialCallback)

row.MouseButton1Click:Connect(function()
    current = not current
    if Flag then
        Flags[Flag].Value = current
        save()
    end
    apply(true)
    if Library._sfx then
        Library._sfx(current and "toggleOn" or "toggleOff")
    end
end)

row:SetAttribute("NoSelectSfx", true)

local api = {
    Set = function(v, silent)
        current = v == true
        if Flag then Flags[Flag].Value = current end
        apply(not silent)
    end,
    Get = function() return current end,
    SetText = function(v) l10n.set(lbl, "Text", tostring(v)) end,
}
    if Flag then Flags[Flag].Set = api.Set end
    return api
end

function CategoryElements:CreateSlider(SliderText, IconName, Min, Max, Default, Flag, Callback, Step)
    if type(IconName) == "number" then
        Callback = Flag; Flag = Default; Default = Max; Max = Min; Min = IconName; IconName = nil
    end
    if type(Flag) == "function" then
        Callback = Flag; Flag = nil
    end
    if Flag and SavedFlags[Flag] ~= nil then
        Default = SavedFlags[Flag]
    end
    Step = tonumber(Step) or 1
    if Step <= 0 then Step = 1 end
    local function quantize(v)
        local n = math.clamp(Min + math.floor(((tonumber(v) or Min) - Min) / Step + 0.5) * Step, Min, Max)
        return tonumber(string.format("%.8f", n)) or n
    end
    local value = quantize(tonumber(Default) or Min)
    if Flag then
        Flags[Flag] = { Type = "Slider", Value = value }
    end

    local row = newRow("Frame")
    local badge = new("TextLabel", {
        Position = UDim2.new(0, 7, 0.5, -7),
        Size = UDim2.fromOffset(18, 14),
        BorderSizePixel = 0,
    }, row)
bind(badge, "BackgroundColor3", "Accent")
bind(badge, "TextColor3", "Cream")
bindFont(badge, 10, true)

local iconImg
local asset = resolveIcon(IconName)
if asset then
    iconImg = new("ImageLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(16, 16),
        Image = asset,
    }, row)
bind(iconImg, "ImageColor3", "Accent")
end
local lbl = addLabel(row, SliderText, 36, 0.6)
bind(lbl, "TextColor3", "Ink")

local function layout()
    local bw = math.max(16, 8 + 6 * #badge.Text)
    badge.Size = UDim2.fromOffset(bw, 14)
    local x = 7 + bw + 8
    if iconImg then
        iconImg.Position = UDim2.new(0, x, 0.5, -8)
        x = x + 22
    end
    lbl.Position = UDim2.new(0, x, 0, 0)
    lbl.Size = UDim2.new(1, -(x + 140), 1, 0)
end

local track = new("Frame", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -16, 0.5, 0),
    Size = UDim2.new(0.3, 0, 0, 22),
    BackgroundTransparency = 1,
    Active = true,
}, row)
new("UISizeConstraint", { MinSize = Vector2.new(72, 22), MaxSize = Vector2.new(120, 22) }, track)

local N = 32
local ticks, dots = {}, {}
for i = 1, N do
    local px = (i - 0.5) / N
    dots[i] = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(px, 0, 0.5, 0),
        Size = UDim2.fromOffset(1, 1),
        BorderSizePixel = 0,
    }, track)
ticks[i] = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(px, 0, 0.5, 0),
    Size = UDim2.fromOffset(1, 8),
    BorderSizePixel = 0,
}, track)
end
local thumb = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Size = UDim2.fromOffset(2, 12),
    BorderSizePixel = 0,
    ZIndex = 2,
}, track)
bind(thumb, "BackgroundColor3", "Ink")

local function render()
    local f = (Max == Min) and 0 or (value - Min) / (Max - Min)
    badge.Text = tostring(value)
    layout()
    thumb.Position = UDim2.new(f, 0, 0.5, 0)
    for i = 1, N do
        local filled = ((i - 0.5) / N) <= f
        ticks[i].BackgroundColor3 = Theme.Ink
        ticks[i].BackgroundTransparency = filled and 0 or 1
        dots[i].BackgroundColor3 = Theme.Ink
        dots[i].BackgroundTransparency = filled and 1 or 0.35
    end
end
render()
table.insert(lookers, { row = row, fn = render })

makeDrag(track, function(input)
    local rel = math.clamp((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
    local newValue = quantize(Min + (Max - Min) * rel)
    local changed = newValue ~= value
    value = newValue
    render()
    if changed and Library._sfx then

        Library._sfx("slider")
    end
    if Flag then
        Flags[Flag].Value = value
    end
    if Callback then
        Callback(value)
    end
end, function()
if Flag then
    save()
end
end)

local api = {
    Set = function(v)
        value = quantize(v)
        if Flag then Flags[Flag].Value = value end
        render()
    end,
    Get = function() return value end,
    SetText = function(v) l10n.set(lbl, "Text", tostring(v)) end,
}
    if Flag then Flags[Flag].Set = api.Set end
    return api
end

function CategoryElements:CreateColorPicker(PickerText, IconName, DefaultColor, Flag, Callback)
    if typeof(IconName) == "Color3" then
        Callback = Flag; Flag = DefaultColor; DefaultColor = IconName; IconName = nil
    end
    if type(Flag) == "function" then
        Callback = Flag; Flag = nil
    end
    if Flag and SavedFlags[Flag] ~= nil then
        local sv = SavedFlags[Flag]
        if type(sv) == "table" and sv[3] then
            DefaultColor = Color3.fromRGB(sv[1], sv[2], sv[3])
        end
    end
    DefaultColor = DefaultColor or WHITE

    local Hue, Sat, Val = DefaultColor:ToHSV()
    local current = DefaultColor
    if Flag then
        Flags[Flag] = { Type = "ColorPicker", Value = arr(DefaultColor) }
    end

    local expanded = false
    local container = newRow("Frame", 28)
    container.ClipsDescendants = true
    local header = new("TextButton", {
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        Size = UDim2.new(1, 0, 0, 28),
    }, container)
local marker, hasIcon = addMarker(header, IconName)
local lbl = addLabel(header, PickerText, hasIcon and 32 or 30, 1, 100)
local hexLbl = new("TextLabel", {
    BackgroundTransparency = 1,
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -32, 0.5, 0),
    Size = UDim2.fromOffset(62, 20),
    TextXAlignment = Enum.TextXAlignment.Right,
}, header)
bindFont(hexLbl, 11, true)
local swatch = new("Frame", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -10, 0.5, 0),
    Size = UDim2.fromOffset(16, 16),
    BorderSizePixel = 0,
    BackgroundColor3 = DefaultColor,
}, header)
local sst = new("UIStroke", { Thickness = 1 }, swatch)
bind(sst, "Color", "Accent")

hoverable({
    row = container, target = header, marker = marker, hasIcon = hasIcon,
    labels = { lbl, hexLbl }, noDiamond = true, wipeHeight = 28,
})

local svBox = new("Frame", {
    Position = UDim2.fromOffset(8, 34), Size = UDim2.new(1, -16, 0, 92),
    BorderSizePixel = 0, BackgroundColor3 = Color3.fromHSV(Hue, 1, 1),
    ClipsDescendants = true, Visible = false,
}, container)
local satO = new("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = WHITE }, svBox)
new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }) }, satO)
local valO = new("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = Color3.new(0, 0, 0) }, svBox)
new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }) }, valO)
local svCursor = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(9, 9),
    BorderSizePixel = 0, BackgroundColor3 = WHITE, ZIndex = 5,
}, svBox)
new("UIStroke", { Thickness = 2, Color = Color3.new(0, 0, 0) }, svCursor)
local svBtn = new("TextButton", {
    BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), ZIndex = 6,
}, svBox)

local hueBar = new("Frame", {
    Position = UDim2.fromOffset(8, 132), Size = UDim2.new(1, -16, 0, 14),
    BorderSizePixel = 0, Visible = false,
}, container)
new("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)),
        ColorSequenceKeypoint.new(0.166, Color3.fromHSV(1 / 6, 1, 1)),
        ColorSequenceKeypoint.new(0.333, Color3.fromHSV(2 / 6, 1, 1)),
        ColorSequenceKeypoint.new(0.5, Color3.fromHSV(3 / 6, 1, 1)),
        ColorSequenceKeypoint.new(0.666, Color3.fromHSV(4 / 6, 1, 1)),
        ColorSequenceKeypoint.new(0.833, Color3.fromHSV(5 / 6, 1, 1)),
        ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)),
    }),
}, hueBar)
local hueCursor = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(Hue, 0, 0.5, 0),
    Size = UDim2.new(0, 5, 1, 4), BorderSizePixel = 0, BackgroundColor3 = WHITE, ZIndex = 5,
}, hueBar)
new("UIStroke", { Thickness = 2, Color = Color3.new(0, 0, 0) }, hueCursor)
local hueBtn = new("TextButton", {
    BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), ZIndex = 6,
}, hueBar)

local function refreshHex()
    hexLbl.Text = toHex(current)
end
refreshHex()
local function commit(silent)
    current = Color3.fromHSV(Hue, Sat, Val)
    swatch.BackgroundColor3 = current
    refreshHex()
    if Flag then
        Flags[Flag].Value = arr(current)
    end
    if not silent and Callback then
        Callback(current)
    end
end
svCursor.Position = UDim2.new(Sat, 0, 1 - Val, 0)

makeDrag(svBtn, function(input)
    Sat = math.clamp((input.Position.X - svBox.AbsolutePosition.X) / svBox.AbsoluteSize.X, 0, 1)
    Val = 1 - math.clamp((input.Position.Y - svBox.AbsolutePosition.Y) / svBox.AbsoluteSize.Y, 0, 1)
    svCursor.Position = UDim2.new(Sat, 0, 1 - Val, 0)
    commit()
end, function()
if Flag then save() end
end)
makeDrag(hueBtn, function(input)
    Hue = math.clamp((input.Position.X - hueBar.AbsolutePosition.X) / hueBar.AbsoluteSize.X, 0, 1)
    hueCursor.Position = UDim2.new(Hue, 0, 0.5, 0)
    svBox.BackgroundColor3 = Color3.fromHSV(Hue, 1, 1)
    commit()
end, function()
if Flag then save() end
end)

header.MouseButton1Click:Connect(function()
    expanded = not expanded
    svBox.Visible = expanded
    hueBar.Visible = expanded
    TweenService:Create(container, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
        Size = UDim2.new(1, 0, 0, expanded and 154 or 28),
    }):Play()
end)
local api = {
    Set = function(value, silent)
        if type(value) == "table" then value = c3(value) end
        if typeof(value) ~= "Color3" then return end
        Hue, Sat, Val = value:ToHSV()
        hueCursor.Position = UDim2.new(Hue,0,0.5,0)
        svCursor.Position = UDim2.new(Sat,0,1-Val,0)
        svBox.BackgroundColor3 = Color3.fromHSV(Hue,1,1)
        commit(silent)
    end,
    Get = function() return current end,
}
if Flag then Flags[Flag].Set = api.Set end
return api
end

local function buildDropdown(multi, text, icon, options, default, flag, callback)
    local selSet, selOrder, currentVal = {}, {}, nil
    if multi then
        for _, v in ipairs(default or {}) do
            if not selSet[v] then
                selSet[v] = true
                table.insert(selOrder, v)
            end
        end
    else
        currentVal = default
    end
    if flag then
        Flags[flag] = { Type = multi and "MultiDropdown" or "Dropdown", Value = multi and selOrder or currentVal }
    end

    local isOpen = false
    local container = newRow("Frame", 28)
    container.ClipsDescendants = true
    local header = new("TextButton", {
        BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 28),
    }, container)
local marker, hasIcon = addMarker(header, icon)
local lbl = addLabel(header, "", hasIcon and 32 or 30, 1, 22)
local arrow = new("TextLabel", {
    BackgroundTransparency = 1,
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -8, 0.5, 0),
    Size = UDim2.fromOffset(16, 20),
    Text = "▼",
}, header)
bindFont(arrow, 10, true)
hoverable({
    row = container, target = header, marker = marker, hasIcon = hasIcon,
    labels = { lbl, arrow }, noDiamond = true, wipeHeight = 28,
})

local function headerText()
    if multi then
        return text .. " : " .. (#selOrder == 0 and "None" or joinList(selOrder))
    end
    return text .. " : " .. (currentVal ~= nil and tostring(currentVal) or "")
end
l10n.set(lbl, "Text", headerText())

local listTop = multi and 56 or 30
local listFrame = new("Frame", {
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(0, 28),
    Size = UDim2.new(1, 0, 1, -28),
}, container)
bind(listFrame, "BackgroundColor3", listColor)

local search = new("TextBox", {
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(4, 3),
    Size = UDim2.new(1, -8, 0, 24),
    PlaceholderText = "Search",
    Text = "",
    ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, listFrame)
new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, search)
bind(search, "BackgroundColor3", inputColor)
bind(search, "TextColor3", "Ink")
bind(search, "PlaceholderColor3", dimInk)
bindFont(search, 12, false)

local scroll = new("ScrollingFrame", {
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(0, listTop),
    Size = UDim2.new(1, 0, 1, -listTop),
    ScrollBarThickness = 3,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, listFrame)
bind(scroll, "ScrollBarImageColor3", "Accent")
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, scroll)

local entries = {}
local function visibleCount()
    local n = 0
    for _, e in ipairs(entries) do
        if e.btn.Visible then n += 1 end
    end
    return n
end
local function updateSize()
    local target = isOpen and (28 + listTop + math.min(visibleCount(), 6) * 24 + 4) or 28
    TweenService:Create(container, TweenInfo.new(0.18), { Size = UDim2.new(1, 0, 0, target) }):Play()
    arrow.Text = isOpen and "▲" or "▼"
end
local function paintMarks()
    for _, e in ipairs(entries) do
        local selected
        if multi then selected = selSet[e.value] == true else selected = currentVal == e.value end
        e.mark.Text = selected and "◆" or ""
    end
    l10n.set(lbl, "Text", headerText())
end
local function fire()
    if flag then
        Flags[flag].Value = multi and selOrder or currentVal
        save()
    end
    if callback then
        callback(multi and selOrder or currentVal)
    end
end
local function setChecked(e, state, silent)
    if state and not selSet[e.value] then
        selSet[e.value] = true
        table.insert(selOrder, e.value)
    elseif (not state) and selSet[e.value] then
        selSet[e.value] = nil
        for i, v in ipairs(selOrder) do
            if v == e.value then table.remove(selOrder, i) break end
        end
    end
    if not silent then
        paintMarks()
        fire()
    end
end

local function addOption(opt)
    local b = new("TextButton", {
        BackgroundTransparency = 1, BorderSizePixel = 0, AutoButtonColor = false,
        Text = "", Size = UDim2.new(1, 0, 0, 24),
    }, scroll)
local mark = new("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 0), Size = UDim2.fromOffset(16, 24),
}, b)
bindFont(mark, 10, true)
bind(mark, "TextColor3", "Accent")
local ol = new("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -36, 1, 0),
    Text = tostring(opt), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
}, b)
bindFont(ol, 13, false)
bind(ol, "TextColor3", "Ink")
local entry = { btn = b, value = opt, mark = mark, label = ol, text = string.lower(tostring(opt)) }
table.insert(entries, entry)

b.MouseEnter:Connect(function()
    b.BackgroundTransparency = 0
    b.BackgroundColor3 = Theme.Accent
    ol.TextColor3 = Theme.Cream
    mark.TextColor3 = Theme.Cream
end)
b.MouseLeave:Connect(function()
    b.BackgroundTransparency = 1
    ol.TextColor3 = Theme.Ink
    mark.TextColor3 = Theme.Accent
end)
b.MouseButton1Click:Connect(function()
    if multi then
        setChecked(entry, not selSet[opt])
    else
        currentVal = opt
        isOpen = false
        paintMarks()
        updateSize()
        fire()
    end
end)
end

local function rebuild(newOptions)
    for _, e in ipairs(entries) do
        e.btn:Destroy()
    end
    table.clear(entries)
    for _, opt in ipairs(newOptions or {}) do
        addOption(opt)
    end
    paintMarks()
    updateSize()
end

if multi then
    local quick = new("Frame", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 24),
    }, listFrame)
local function quickBtn(txt, xScale, fn)
    local qb = new("TextButton", {
        BorderSizePixel = 0, AutoButtonColor = false, Text = txt,
        Position = UDim2.new(xScale, xScale == 0 and 4 or 2, 0, 1),
        Size = UDim2.new(0.5, -6, 0, 22),
    }, quick)
bind(qb, "BackgroundColor3", "Row")
bind(qb, "TextColor3", "Ink")
bindFont(qb, 12, true)
qb.MouseButton1Click:Connect(fn)
end
quickBtn("Select All", 0, function()
    for _, e in ipairs(entries) do
        if e.btn.Visible then setChecked(e, true, true) end
    end
    paintMarks()
    fire()
end)
quickBtn("Clear All", 0.5, function()
    for _, e in ipairs(entries) do
        if e.btn.Visible then setChecked(e, false, true) end
    end
    paintMarks()
    fire()
end)
end

header.MouseButton1Click:Connect(function()
    isOpen = not isOpen
    search.Text = ""
    for _, e in ipairs(entries) do
        e.btn.Visible = true
    end
    updateSize()
end)
search:GetPropertyChangedSignal("Text"):Connect(function()
    local q = string.lower(search.Text or "")
    for _, e in ipairs(entries) do
        e.btn.Visible = q == "" or string.find(e.text, q, 1, true) ~= nil
            or string.find(string.lower(e.label.Text), q, 1, true) ~= nil
    end
    updateSize()
end)

rebuild(options)

local api = {}
function api:Refresh(newOptions)
    options = newOptions or options
    if multi then
        local keep = {}
        for _, item in ipairs(selOrder) do if table.find(options, item) then table.insert(keep, item) end end
        selSet = {}
        table.clear(selOrder)
        for _, item in ipairs(keep) do selSet[item] = true; table.insert(selOrder, item) end
    elseif currentVal ~= nil and currentVal ~= "" and not table.find(options, currentVal) then
        currentVal = ""
    end
    if flag then Flags[flag].Value = multi and selOrder or currentVal end
    rebuild(options)
end
function api:SetText(v)
    text = tostring(v)
    paintMarks()
end
function api:SetOptions(newOptions)
    options = newOptions or {}
    if multi then
        selSet = {}
        table.clear(selOrder)
    end
    rebuild(options)
    if multi then fire() end
end
if multi then
    function api:GetSelected()
        return selOrder
    end
    function api:SetSelected(list, silent)
        for _, e in ipairs(entries) do
            local want = false
            for _, v in ipairs(list or {}) do
                if v == e.value then want = true break end
            end
            setChecked(e, want, true)
        end
        paintMarks()
        if silent then
            if flag then Flags[flag].Value = selOrder end
        else fire() end
    end
else
    function api:GetValue() return currentVal end
    function api:SetValue(v, silent)
        currentVal = v
        paintMarks()
        if silent then
            if flag then Flags[flag].Value = currentVal end
        else fire() end
    end
end
if flag then
    Flags[flag].Set = function(value,silent)
        if multi then api:SetSelected(type(value)=="table" and value or {},silent)
        else api:SetValue(value,silent) end
    end
end
return api
end

function CategoryElements:CreateDropdown(DropdownText, IconName, Options, Default, Flag, Callback)
    if type(IconName) == "table" then
        Callback = Flag; Flag = Default; Default = Options; Options = IconName; IconName = nil
    end
    if type(Flag) == "function" then
        Callback = Flag; Flag = nil
    end
    if type(Default) == "function" then
        Callback = Default; Default = nil; Flag = nil
    end
    if Flag and SavedFlags[Flag] ~= nil then
        Default = SavedFlags[Flag]
    end
    return buildDropdown(false, DropdownText, IconName, Options, Default, Flag, Callback)
end

function CategoryElements:CreateMultiDropdown(DropdownText, IconName, Options, DefaultSelected, Flag, Callback)
    if type(IconName) == "table" then
        Callback = Flag; Flag = DefaultSelected; DefaultSelected = Options; Options = IconName; IconName = nil
    end
    if type(Flag) == "function" then
        Callback = Flag; Flag = nil
    end
    if type(DefaultSelected) == "function" then
        Callback = DefaultSelected; DefaultSelected = nil; Flag = nil
    end
    if Flag and type(SavedFlags[Flag]) == "table" then
        DefaultSelected = SavedFlags[Flag]
    end
    return buildDropdown(true, DropdownText, IconName, Options, DefaultSelected, Flag, Callback)
end

function CategoryElements:CreateProgressBar(options)
    options = type(options) == "table" and options or { Title = options }
    local min = fit(options.Min, 0, -1e9, 1e9)
    local max = fit(options.Max, 100, -1e9, 1e9)
    if max <= min then max = min + 100 end
    local current, tween
    local row = newRow("Frame", 48)
    row.Name = "ProgressBar"
    local header = new("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1 }, row)
    local _, hasIcon = addMarker(header, options.Icon or "lucide-activity")
    local title = addLabel(header, tostring(options.Title or "Progress"), hasIcon and 32 or 30, 1, 60)
    bind(title, "TextColor3", "Ink")
    local percent = new("TextLabel", {
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0),
        Size = UDim2.fromOffset(58, 28), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Right,
    }, header)
    bindFont(percent, 12, true)
    bind(percent, "TextColor3", "Ink")
    local track = new("Frame", {
        Name = "Track", Position = UDim2.fromOffset(10, 32), Size = UDim2.new(1, -20, 0, 6),
        BorderSizePixel = 0, ClipsDescendants = true,
    }, row)
    bind(track, "BackgroundColor3", "Line")
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
    local fill = new("Frame", { Name = "Fill", BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, track)
    bind(fill, "BackgroundColor3", function(theme)
        return typeof(options.Color) == "Color3" and options.Color or theme.Team
    end)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
    local api = {}
    function api:SetValue(value, animate)
        current = fit(value, current or min, min, max)
        local ratio = (current - min) / (max - min)
        local size = UDim2.fromScale(ratio, 1)
        percent.Text = tostring(math.floor(ratio * 100 + 0.5)) .. "%"
        if tween then tween:Cancel(); tween = nil end
        if animate == false or options.Animated == false then
            fill.Size = size
        else
            tween = TweenService:Create(fill, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = size })
            tween:Play()
        end
        return current
    end
    function api:GetValue() return current end
    function api:SetTitle(value) l10n.set(title, "Text", tostring(value or "")) end
    api:SetValue(options.Value, false)
    return api
end

function CategoryElements:CreateSegmentedControl(options)
    assert(type(options) == "table" and type(options.Options) == "table", "SegmentedControl requires Options")
    local choices = {}
    for _, raw in ipairs(options.Options) do
        local key = type(raw) == "table" and raw.Value or raw
        local label = type(raw) == "table" and raw.Label or key
        if type(key) == "string" and key ~= "" and not choices[key] then
            table.insert(choices, { key = key, label = tostring(label or key) })
            choices[key] = true
        end
    end
    assert(#choices >= 2 and #choices <= 4, "SegmentedControl requires 2–4 distinct string choices")
    local current = choices[options.Value] and options.Value or choices[1].key
    local row = newRow("Frame", 72)
    row.Name = "SegmentedControl"
    local header = new("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1 }, row)
    local _, hasIcon = addMarker(header, options.Icon or "lucide-sliders")
    bind(addLabel(header, tostring(options.Title or "Options"), hasIcon and 32 or 30), "TextColor3", "Ink")
    local tray = new("Frame", {
        Position = UDim2.fromOffset(8, 25), Size = UDim2.new(1, -16, 0, 42), BackgroundTransparency = 1,
    }, row)
    local buttons = {}
    local function segmentColors(theme, key)
        if key ~= current then return theme.Input, theme.Ink end
        local col = theme.Team
        local light = 0.299 * col.R + 0.587 * col.G + 0.114 * col.B
        return col, light > 0.60 and Color3.fromRGB(18,18,20) or Color3.new(1,1,1)
    end
    local api = {}
    function api:SetValue(key, silent)
        if not choices[key] or current == key then return false end
        current = key
        for value, button in pairs(buttons) do
            button.BackgroundColor3, button.TextColor3 = segmentColors(Theme, value)
        end
        if not silent and type(options.Callback) == "function" then task.spawn(options.Callback, key) end
        return true
    end
    function api:GetValue() return current end
    for i, entry in ipairs(choices) do
        local key = entry.key
        local button = new("TextButton", {
            Name = "Segment_" .. key, Text = entry.label, TextTruncate = Enum.TextTruncate.AtEnd,
            Position = UDim2.new((i - 1) / #choices, 2, 0, 0), Size = UDim2.new(1 / #choices, -4, 1, 0),
            BorderSizePixel = 0, AutoButtonColor = true,
        }, tray)
        buttons[key] = button
        new("UICorner", { CornerRadius = UDim.new(0, 8) }, button)
        bindFont(button, 12, true)
        bind(button, "BackgroundColor3", function(theme) local bg = segmentColors(theme, key); return bg end)
        bind(button, "TextColor3", function(theme) local _, fg = segmentColors(theme, key); return fg end)
        button.Activated:Connect(function() api:SetValue(key) end)
    end
    return api
end

function CategoryElements:CreateStatusCard(options)
    options = type(options) == "table" and options or { Title = options }
    local styles = {
        Info = { "lucide-info" },
        Success = { "lucide-check", Color3.fromRGB(52, 199, 89) },
        Warning = { "lucide-alert-triangle", Color3.fromRGB(255, 159, 10) },
        Error = { "lucide-x", Color3.fromRGB(255, 69, 58) },
    }
    local kind = styles[options.Kind] and options.Kind or "Info"
    local iconOverride = options.Icon
    local detail = tostring(options.Text or "")
    local height = options.Multiline and math.clamp(60+14*math.ceil(#detail/40),72,280) or 56
    local row = newRow("Frame", height)
    row.Name = "StatusCard"
    local accent = new("Frame", {
        Position = UDim2.fromOffset(0, 6), Size = UDim2.new(0,3,1,-12), BorderSizePixel = 0,
    }, row)
    local image = new("ImageLabel", {
        Name = "StatusIcon", Position = UDim2.fromOffset(12, 20), Size = UDim2.fromOffset(16, 16),
        BackgroundTransparency = 1,
    }, row)
    local function tone(theme) return styles[kind][2] or theme.Team end
    bind(accent, "BackgroundColor3", tone)
    if options.PreserveIconColor then
        image.Size=UDim2.fromOffset(28,28)
        image.Position=UDim2.fromOffset(7,14)
        image.ImageColor3=Color3.new(1,1,1)
        if typeof(options.ImageRectOffset)=="Vector2" then image.ImageRectOffset=options.ImageRectOffset end
        if typeof(options.ImageRectSize)=="Vector2" then image.ImageRectSize=options.ImageRectSize end
    else bind(image, "ImageColor3", tone) end
    local title = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(38, 8), Size = UDim2.new(1, -48, 0, 16),
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
    local body = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(38, 27), Size = UDim2.new(1, -48, 1, -33),
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
        TextWrapped=options.Multiline==true, TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
    bind(title, "TextColor3", "Ink")
    bind(body, "TextColor3", function(theme) return theme.Ink:Lerp(theme.Row, 0.25) end)
    bindFont(title, 13, true)
    bindFont(body, 11, false)
    local api = { Row = row }
    function api:SetStatus(update)
        if type(update) ~= "table" then return end
        if styles[update.Kind] then kind = update.Kind end
        if update.Icon ~= nil then iconOverride = update.Icon end
        if update.Title ~= nil then l10n.set(title, "Text", tostring(update.Title)) end
        if update.Text ~= nil then l10n.set(body, "Text", tostring(update.Text)) end
        image.Image = resolveLogo(iconOverride) or resolveIcon(styles[kind][1]) or ""
        accent.BackgroundColor3 = tone(Theme)
        if not options.PreserveIconColor then image.ImageColor3=tone(Theme) end
    end
    api:SetStatus({ Title = options.Title or "Status", Text = options.Text or "", Kind = kind, Icon = options.Icon })
    return api
end

return CategoryElements, CategoryPage, btn
end

WindowElements.Flags = Flags
WindowElements.ApplyTeamColor = function(instance, property)
    bind(instance, property or "BackgroundColor3", "Team")
end
WindowElements.UpdateTeamColor = function(color)
    runThemeTransition(function()
        Theme.Team = color
        refreshTheme()
    end)
end
WindowElements.GetTeamColor = function()
    return Theme.Team
end
WindowElements.UpdateBackgroundImage = UpdateBackgroundImage
WindowElements.UpdateBackgroundImageTransparency = UpdateBackgroundImageTransparency
WindowElements.UpdateBackgroundImageEnabled = UpdateBackgroundImageEnabled
WindowElements.GetTheme = function()
    local copy = {}
    for k, v in pairs(Theme) do copy[k] = v end
    return copy
end

function WindowElements:Notify(a, b, c, d)
    FB.sfx("notify")
    return FB.Notify(a, b, c, d)
end
function WindowElements:CreateDialog(opts) return FB.CreateDialog(opts) end
function WindowElements:Confirm(title, content, onYes, onNo) return FB.Confirm(title, content, onYes, onNo) end
function WindowElements:Prompt(title, content, placeholder, callback) return FB.Prompt(title, content, placeholder, callback) end
function WindowElements:SetNotifyPosition(pos) FB.SetNotifyPosition(pos) end
function WindowElements:SetNotifyAnimation(name) FB.SetNotifyAnimation(name) end
function WindowElements:SetLanguage(code)
    local nextCode = localeCode(code)
    if not nextCode then return false end
    if nextCode == Language then return true end
    Language, l10n.code = nextCode, nextCode
    l10n.apply()
    FB.localizeIsland()
    if l10n.changed then l10n.changed(nextCode) end
    if Config.OnLanguageChanged then Config.OnLanguageChanged(nextCode) end
    save()
    return true
end
function WindowElements:GetLanguage() return Language end
function WindowElements:Translate(value) return l10n.translate(value) end
function WindowElements:SetLocalizedText(label, text) l10n.set(label, "Text", tostring(text)) end
function WindowElements:SetIslandEnabled(v) FB.SetIslandEnabled(v) end
function WindowElements:GetIslandEnabled() return IslandEnabled end
WindowElements.Island = FB.Island
function WindowElements:SaveNow() return AS.saveNow() end
function WindowElements:SetAutoSave(v) AS.setEnabled(v) end
function WindowElements:GetAutoSave() return AS.enabled end
function WindowElements:ResetConfig()
    return FB.Confirm("Reset config?", "This clears the settings for this game.", function() AS.reset() end)
end
function WindowElements:SetIslandAnimation(name) FB.SetIslandAnimation(name) end

function WindowElements:GetFlag(name)
    local f = Flags[name]
    if f then return f.Value end
    return nil
end
function WindowElements:SetFlag(name, value)
    local flag = Flags[name]
    if not flag then return false end
    if flag.Set then flag.Set(value, true) else flag.Value = value end
    save()
    return true
end
function WindowElements:SaveConfiguration() return AS.saveNow() end
function WindowElements:GetConfigSaveStatus() return Cloud.status end
function WindowElements:Show() SetWindowOpen(true) end
function WindowElements:Hide() SetWindowOpen(false) end
function WindowElements:ToggleVisibility() ToggleWindowOpen() end
function WindowElements:SetCarIntroEnabled(enabled)
    CarIntro.setEnabled(enabled)
    if CarIntro.prompt then CarIntro.prompt.Answer(enabled, "settings") end
end
function WindowElements:GetCarIntroEnabled() return CarIntroEnabled end
function WindowElements:SetCarBackdropStrength(value)
    CarBackdropStrength = fit(value, CarBackdropStrength, 0.15, 0.90)
    if CarIntro.frame and CarIntro.mode == "parked" then CarIntro.frame.ImageTransparency = 1 - CarBackdropStrength end
    save("intro")
end
function WindowElements:SetSoundEnabled(enabled)
    Library:SetSoundEnabled(enabled)
    save()
end
local function cleanupWindow()
    if CarIntro.destroying then return end
    CarIntro.destroying = true
    if duplicateListener then duplicateListener:Disconnect() end
    AS.flushNow("destroy")
    CarPreference.flush()
    if Cloud.listener then Cloud.listener:Disconnect() end
    if Cloud.nameConn then Cloud.nameConn:Disconnect() end
    CarIntro.unmount()
    FB.cancelAsk()
    for _, c in ipairs(connections) do c:Disconnect() end
end
function WindowElements:Destroy()
    cleanupWindow()
    gui:Destroy()
end
connect(gui.Destroying, cleanupWindow)

connect(UserInputService.InputBegan, function(input, processed)
    if listeningKey or processed or not toggleKey then
        return
    end
    if input.KeyCode == toggleKey then
        ToggleWindowOpen()
    end
end)

function WindowElements:SetToggleKey(key)
    if typeof(key) == "EnumItem" and key.EnumType == Enum.KeyCode then
        toggleKey = key
        persistTheme()
        save()
    end
end
function WindowElements:SetMobileStyle(name)
    SetMobileStyle(name)
    save()
end

if Config.ShowSettingsTab ~= false then
    task.defer(function()
        local SettingsTab, SettingsPage = WindowElements:CreateCategory("Settings", "lucide-settings", true)
        local PreviousPage = nil

        local function ShowSettingsPanel()
            if SettingsState.open then return end
            PreviousPage = nil
            for _, page in ipairs(ContentContainer:GetChildren()) do
                if page:IsA("ScrollingFrame") and page ~= SettingsPage and page.Visible then
                    PreviousPage = page
                    cancelPageAnimation(page)
                    page.Visible = false
                end
            end
            SettingsPage.Visible = true
            AnimatePageIn(SettingsPage)
            SettingsState.open = true
            CarIntro.onTabChanged()
        end
        local function HideSettingsPanel()
            if not SettingsState.open then return end
            cancelPageAnimation(SettingsPage)
            SettingsPage.Visible = false
            if PreviousPage and PreviousPage.Parent then
                PreviousPage.Visible = true
                AnimatePageIn(PreviousPage)
                CarIntro.onTabChanged()
            end
            SettingsState.open = false
        end
        ToggleSettingsVisibility = function()
            if SettingsState.open then HideSettingsPanel() else ShowSettingsPanel() end
        end
        OpenSettingsFn = ShowSettingsPanel
        CloseSettingsFn = HideSettingsPanel

        local TransPercent = math.floor(GTrans * 100 + 0.5)
        local BuildSettingsUI

        local function applyPreset(name)
            if not Presets[name] then return end
            runThemeTransition(function()
                loadPreset(Presets[name])
                CurrentPreset = name
                refreshTheme()
                persistTheme()
                BuildSettingsUI()
                save()
            end)
        end

        BuildSettingsUI = function()
            local T = Translations[Language] or Translations.en
            for _, child in ipairs(SettingsPage:GetChildren()) do
                if not (child:IsA("UIListLayout") or child:IsA("UIPadding") or child.Name == "Heading") then
                    child:Destroy()
                end
            end

            l10n.changed = nil
            local languageControl = SettingsTab:CreateSegmentedControl({
                Title = "Language", Icon = "lucide-languages", Value = Language,
                Options = {
                    { Value = "en", Label = "English" },
                    { Value = "vi", Label = "Tiếng Việt" },
                },
                Callback = function(value) WindowElements:SetLanguage(value) end,
            })
            l10n.changed = function(code) languageControl:SetValue(code, true) end
            SettingsTab:CreateLabel(T.PresetHeader, "lucide-palette")
            SettingsTab:CreateDropdown(T.PresetLabel, "lucide-palette", PresetOrder, CurrentPreset, nil, function(selected)
                applyPreset(selected)
            end)

            SettingsTab:CreateDropdown(T.PageAnimationLabel, "lucide-panels-top-left", PageAnimationOrder, PageAnimation, nil, function(selected)
                if not containsOption(PageAnimationOrder, selected) then return end
                PageAnimation = selected
                persistTheme()
                save()
            end)

            SettingsTab:CreateDropdown(T.OpenCloseAnimationLabel, "lucide-sparkles", OpenCloseAnimationOrder, OpenCloseAnimation, nil, function(selected)
                if not containsOption(OpenCloseAnimationOrder, selected) then return end
                OpenCloseAnimation = selected
                persistTheme()
                save()
            end)

            SettingsTab:CreateDropdown(T.NotifyAnimationLabel or "Notification Animation", "lucide-bell", NotifyAnimationOrder, NotifyAnimation, nil, function(selected)
                if not containsOption(NotifyAnimationOrder, selected) then return end
                FB.SetNotifyAnimation(selected)
                save()
                FB.Notify({ Title = "Notification", Content = "Animation: " .. selected, Type = "Info", Duration = 2.5 })
            end)

            SettingsTab:CreateDropdown(T.NotifyPositionLabel or "Notification Position", "lucide-layout", NotifyPositionOrder, NotifyPosition, nil, function(selected)
                if not containsOption(NotifyPositionOrder, selected) then return end
                FB.SetNotifyPosition(selected)
                save()
                FB.Notify({ Title = "Notification", Content = "Position: " .. selected, Type = "Success", Duration = 2.5 })
            end)

            SettingsTab:CreateDropdown(T.IslandAnimationLabel or "Island Animation", "lucide-sparkles", IslandAnimationOrder, IslandAnimation, nil, function(selected)
                if not containsOption(IslandAnimationOrder, selected) then return end
                FB.SetIslandAnimation(selected)
                save()
                FB.Island:Show({ Title = "Island animation", Text = selected, Type = "Info", Duration = 2.2, Sound = false, Animation = selected })
            end)

            SettingsTab:CreateLabel("Customize Island", "lucide-sliders")
            SettingsTab:CreateSegmentedControl({
                Title = "Island effects", Value = IslandOptions.Effects,
                Options = {
                    { Value = "Full", Label = "Full" },
                    { Value = "Soft", Label = "Soft" },
                    { Value = "Off", Label = "Off" },
                },
                Callback = function(value) FB.Island:SetOptions({ Effects = value }) end,
            })
            SettingsTab:CreateSegmentedControl({
                Title = "Idle marker", Value = IslandOptions.Marker,
                Options = {
                    { Value = "Dot", Label = "Dot" },
                    { Value = "Icon", Label = "Icon" },
                    { Value = "Blank", Label = "Blank" },
                },
                Callback = function(value) FB.Island:SetOptions({ Marker = value }) end,
            })
            local markers = { "lucide-activity", "lucide-star", "lucide-bell", "lucide-heart" }
            if not containsOption(markers, IslandOptions.IdleIcon) and type(IslandOptions.IdleIcon) == "string" then
                table.insert(markers, IslandOptions.IdleIcon)
            end
            SettingsTab:CreateDropdown("Idle icon image", "lucide-image",
                markers, IslandOptions.IdleIcon, function(v) FB.Island:SetOptions({ IdleIcon = v }) end)
            SettingsTab:CreateSlider("Idle width", "lucide-move", 54, 180, IslandOptions.IdleWidth,
                function(v) FB.Island:SetOptions({ IdleWidth = v }) end)
            SettingsTab:CreateSlider("Top offset", "lucide-arrow-up", 0, 80, IslandOptions.Offset,
                function(v) FB.Island:SetOptions({ Offset = v }) end)
            SettingsTab:CreateSlider("Press growth (%)", "lucide-scaling", 0, 12, IslandOptions.PressPercent,
                function(v) FB.Island:SetOptions({ PressPercent = v }) end)
            SettingsTab:CreateToggle("Idle pulse", "lucide-activity", IslandOptions.IdlePulse,
                function(v) FB.Island:SetOptions({ IdlePulse = v }) end)
            SettingsTab:CreateColorPicker("Interface accent", "lucide-palette", Theme.Team,
                function(color)
                    Theme.Team = color
                    refreshTheme()
                    save()
                end)
            SettingsTab:CreateButton("Restore Island defaults", "lucide-rotate-ccw", function()
                FB.Island:ResetOptions()
                BuildSettingsUI()
            end)
            SettingsTab:CreateLabel("General settings", "lucide-settings")
            local statusLabel = SettingsTab:CreateLabel("", "lucide-save")
            local labels = {
                saved = "Saved on the server", saving = "Saving to the server…",
                loading = "Loading game settings…", loaded = "Loaded game settings",
                ready = "Server autosave is ready", session = "Only saved this session",
                unavailable = "Server save unavailable", failed = "Server save failed; retrying",
                conflict = "Newer server settings; rejoin", rejoin = "Newer server settings; rejoin",
            }
            Cloud.onStatus = function()
                if statusLabel.Parent then l10n.set(statusLabel, "Text", labels[Cloud.status] or labels.session) end
            end
            Cloud.onStatus()

            SettingsTab:CreateToggle(T.AutoSaveLabel or "Auto Save", "lucide-save", AS.enabled,
                nil, function(v) AS.setEnabled(v) end, true)

            SettingsTab:CreateButton(T.SaveNowLabel or "Save Now", "lucide-save", function()
                AS.saveNow()
            end)

            SettingsTab:CreateButton(T.ResetConfigLabel or "Reset Config", "lucide-trash-2", function()
                FB.Confirm("Reset config?", "This clears the settings for this game.", function() AS.reset() end)
            end)

            SettingsTab:CreateToggle(T.IslandLabel or "Dynamic Island", "lucide-smartphone", IslandEnabled,
                nil, function(v) FB.SetIslandEnabled(v) end, true)

            SettingsTab:CreateSlider(T.OverallScaleLabel, "lucide-scaling", 70, 130, OverallScalePercent, "OverallScalePercent", function(v)
                SetOverallScale(v)
            end)

            SettingsTab:CreateSlider(T.TransparencyLabel, "lucide-glasses", 0, 90, TransPercent, function(v)
                TransPercent = v
                setGlass(v / 100)
                save()
            end)

            SettingsTab:CreateLabel("Car intro and sound", "lucide-sparkles")
            SettingsTab:CreateButton("Car model status", "lucide-info", function()
                local status = (not CarIntroEnabled and "The 3D car is off. No car assets are loaded.")
                    or CarIntro.frame and "3D car is ready."
                    or (EmbeddedCar.state == "unavailable" and "Enable Allow Mesh / Image APIs under Security to show the built-in car.")
                    or "Preparing the built-in car. Open the menu again if the car is not visible yet."
                FB.Notify({ Title = "3D car intro", Content = status, Duration = 5 })
            end)
            CarIntro.settingToggle = SettingsTab:CreateToggle("3D car (intro and backdrop)", "lucide-car", CarIntroEnabled,
                nil, function(v) WindowElements:SetCarIntroEnabled(v) end, true)
            SettingsTab:CreateSlider("Car backdrop visibility (%)", "lucide-image", 15, 90, math.floor(CarBackdropStrength * 100 + 0.5),
                function(v) WindowElements:SetCarBackdropStrength(v / 100) end)
            SettingsTab:CreateToggle("UI sound", "lucide-volume-2", Library.SoundEnabled,
                function(v)
                    WindowElements:SetSoundEnabled(v)
                    if v then Library._sfx("preview") end
                end)
            SettingsTab:CreateButton("Test UI sound", "lucide-play", function()
                if not Library.SoundEnabled or Library.SoundVolume <= 0 then
                    FB.Notify({ Title = "Sound", Content = "Enable sound and raise the volume first.", Duration = 3 })
                else
                    Library._sfx("preview")
                end
            end)
            SettingsTab:CreateSlider(T.SoundVolumeLabel, "lucide-volume-2", 0, 100, math.floor(Library.SoundVolume * 100 + 0.5), function(v)
                Library:SetSoundVolume(v / 100)
                save()
            end)

            if isMobile then
                SettingsTab:CreateDropdown(T.MobileStyleLabel, "lucide-smartphone", MobileStyleOrder, MobileStyle, nil, function(selected)
                    SetMobileStyle(selected)
                    save()
                end)

                SettingsTab:CreateSlider(T.ToggleButtonScaleLabel, "lucide-move", 50, 180, ToggleButtonScalePercent, "ToggleButtonScalePercent", function(v)
                    SetToggleButtonScale(v)
                end)
            else
                local keyBtn
                local function keyText()
                    return T.ToggleKeyLabel .. " : " .. (toggleKey and toggleKey.Name or "None")
                end
                keyBtn = SettingsTab:CreateButton(keyText(), "lucide-keyboard", function()
                    if listeningKey then return end
                    listeningKey = true
                    keyBtn.SetText(T.PressKey)
                    local conn
                    conn = UserInputService.InputBegan:Connect(function(input)
                        if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
                        if input.KeyCode == Enum.KeyCode.Unknown then return end
                        conn:Disconnect()
                        if input.KeyCode ~= Enum.KeyCode.Escape then
                            toggleKey = input.KeyCode
                            persistTheme()
                            save()
                        end
                        keyBtn.SetText(keyText())
                        task.defer(function()
                            listeningKey = false
                        end)
                    end)
                end)
            end
        end

        BuildSettingsUI()
    end)
end

local function useSavedCarChoice()
    if CarPolicy.disabled or type(carSetting) == "boolean" then return end
    local saved
    if CarPolicy.managed then saved = AppleHubCarPreference.read() end
    if type(saved) ~= "boolean" and not Cloud.remote then saved = LocalPlayer:GetAttribute(CarPreference.Name) end
    if type(saved) ~= "boolean" then return end
    if CarPolicy.managed and type(AppleHubCarPreference.read()) ~= "boolean" then AppleHubCarPreference.write(saved) end
    if CarIntro.prompt then
        CarIntro.prompt.Answer(saved, "loaded")
    else
        CarIntro.setEnabled(saved, false)
    end
end
connect(LocalPlayer:GetAttributeChangedSignal(CarPreference.Name), useSavedCarChoice)

function CarIntro.openAfterChoice()
    if not CarIntro.startupPending or CarIntro.opening then return end
    CarIntro.opening = true
    local wasGated = CarIntro.choiceGate
    CarIntro.releaseGate()
    if wasGated then FB.resumeIsland() end
    if Config.StartOpen == false and desiredWindowOpen ~= true then
        CarIntro.startupPending = false
        return
    end
    task.spawn(function()
        local deadline = os.clock() + 12
        while gui.Parent and CarIntroEnabled and desiredWindowOpen ~= false do
            local ok, mounted = pcall(CarIntro.mount)
            if not ok or mounted or EmbeddedCar.state ~= "building" or os.clock() >= deadline then break end
            task.wait(.04)
        end
        CarIntro.startupPending = false
        if not gui.Parent then return end
        if desiredWindowOpen ~= false then SetWindowOpen(true) end
        if toggleKey and not isMobile and Config.ToggleHint ~= false then
            FB.Notify({ Title = WindowName, Content = "Press [ " .. toggleKey.Name .. " ] to hide GUI", Type = "Info", Duration = 4 })
        end
    end)
end

if Config.StartOpen ~= false or CarPolicy.prompt then
    CarIntro.startupPending = true
    task.defer(function()
        -- The loader releases its viewport after NierReady. Let it close first so the
        -- menu can show its prompt and mesh budget is not consumed by two cars at once.
        if CarPolicy.managed then
            local launcher = playerGui:FindFirstChild("AppleHub_IntroLoader")
            if launcher and launcher:GetAttribute("AppleHubLoader") == true then
                local deadline = os.clock() + 6
                while gui.Parent and launcher.Parent and os.clock() < deadline do task.wait(.05) end
            end
        end
        if not gui.Parent then return end
        if CarPolicy.prompt and type(carSetting) ~= "boolean" then
            local started = os.clock()
            repeat
                useSavedCarChoice()
                if type(carSetting) == "boolean" or not gui.Parent then break end
                local remote = CarPreference.remote()
                local status = LocalPlayer:GetAttribute("NierCarPreferenceStatus_v1")
                if remote and status and status ~= "loading" then
                    task.wait(.10)
                    useSavedCarChoice()
                    break
                end
                if Cloud.remote or (not remote and os.clock() - started >= .65) then break end
                task.wait(.05)
            until os.clock() - started >= 4
            if not gui.Parent then return end
            if type(carSetting) ~= "boolean" then
                CarIntro.prompt = WindowElements.Island:Ask({
                    Title = "Enable the 3D car intro?",
                    Text = "Choose No on slower devices.",
                    Icon = "lucide-car", Exclusive = true, Animation = "Glide", Typewriter = false, Sound = false,
                    Callback = function(value, reason)
                        CarIntro.prompt = nil
                        if not gui.Parent or reason == "destroyed" then return end
                        if reason == "answered" then CarIntro.setEnabled(value, true)
                        elseif reason == "loaded" then CarIntro.setEnabled(value, false)
                        elseif reason ~= "settings" then
                            -- A cancelled/replaced prompt must not leave the menu gated.
                            CarIntroEnabled = false
                        end
                        task.delay(0.36, function()
                            if gui.Parent and not CarIntro.destroying then CarIntro.openAfterChoice() end
                        end)
                    end,
                })
                return
            end
        end
        CarIntro.openAfterChoice()
    end)
end

local shutdown = new("BindableEvent", { Name = "NierShutdown" }, gui)
connect(shutdown.Event, function() WindowElements:Destroy() end)
local reopen = new("BindableEvent", { Name = "NierReopen" }, gui)
connect(reopen.Event, function()
    if not CarIntro.startupPending then SetWindowOpen(true) end
end)
gui:SetAttribute("NierReady", true)
return WindowElements
end
return Library
