local seekcheck = workspace:FindFirstChild("SeekMovingNewClone") 

if seekcheck then return end

local RunService = game:GetService("RunService")

local Camera = workspace.CurrentCamera



local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraShaker = require(

	ReplicatedStorage:WaitForChild("CameraShaker")

)



-- chặn chạy 2 bản Limbo cùng lúc

local ENV = (getgenv and getgenv()) or _G

if ENV.LimboRunning then return end

ENV.LimboRunning = true



local RenderConnection

local SkyboxCache = setmetatable({}, { __mode = "k" })



local function GetSkyboxes(window)

	local list = SkyboxCache[window]

	if list then return list end

	list = {}

	for _, obj in ipairs(window:GetDescendants()) do

		if obj:IsA("BasePart") and obj.Name == "Skybox" then

			list[#list + 1] = obj

		end

	end

	if #list > 0 then SkyboxCache[window] = list end

	return list

end



local WalkSpeedControl = true



local Lighting = game:GetService("Lighting")



local VignetteColor = Color3.fromRGB(150,118,0)

local MaxBlur = 14

local MaxSaturation = -0.45



local ColorCorrection = Instance.new("ColorCorrectionEffect")

ColorCorrection.Name = "LimboSickness"

ColorCorrection.TintColor = Color3.fromRGB(255,255,255)

ColorCorrection.Saturation = 0

ColorCorrection.Parent = Lighting



local Blur = Instance.new("BlurEffect")

Blur.Name = "LimboBlur"

Blur.Size = 0

Blur.Parent = Lighting



local EffectTween



local function UpdateEffect(value)

	value = math.clamp(value, 0, 1)



	ColorCorrection.TintColor =

		Color3.fromRGB(255,255,255):Lerp(VignetteColor, value)



	ColorCorrection.Saturation = MaxSaturation * value

	Blur.Size = MaxBlur * value

end



local Camera = workspace.CurrentCamera



local CameraShake = CameraShaker.new(

	Enum.RenderPriority.Camera.Value,

	function(cf)

		Camera.CFrame *= cf

	end

)



CameraShake:Start()



CameraShake:ShakeOnce(

	10,

	2,

	0.3,

	3

)



-- kiểm tra nội dung có phải mp3 thật không (header ID3 hoặc frame sync 0xFF)

local function isMp3(data)

	return type(data) == "string" and #data > 200

		and (data:sub(1, 3) == "ID3" or data:byte(1) == 0xFF)

end



-- kiểm tra nội dung có phải ogg thật không (header "OggS")

local function isOgg(data)

	return type(data) == "string" and #data > 200 and data:sub(1, 4) == "OggS"

end



local SERVER = "https://hc-sync.onrender.com"

local HttpService = game:GetService("HttpService")



local ASSET_VERSION = 1 -- tăng khi đổi audio (cùng lúc với v trên server)

local MARKER = "limbo_assets.json"

local Verified = {}

pcall(function()

	if isfile(MARKER) then

		local data = HttpService:JSONDecode(readfile(MARKER))

		if type(data) == "table" and data.v == ASSET_VERSION then

			Verified = data.files or {}

		end

	end

end)



local Loaded, Loading = {}, {}



local function MarkVerified(file)

	Verified[file] = true

	pcall(writefile, MARKER, HttpService:JSONEncode({ v = ASSET_VERSION, files = Verified }))

end



local function FetchAudio(url)

	local ok, data = pcall(game.HttpGet, game, url)

	if ok and isMp3(data) then return data end

	return nil

end



local function LoadAudio(soundgit, filename, asset)

	local file = filename .. ".mp3"



	-- đã kiểm tra từ lần trước: không đọc lại file, không gọi mạng

	if Verified[file] and isfile(file) then

		return (getcustomasset or getsynasset)(file)

	end



	-- file cũ chưa đánh dấu (chỉ nhận khi đang ở bản audio đầu tiên)

	if ASSET_VERSION == 1 and isfile(file) then

		local ok, data = pcall(readfile, file)

		if ok and isMp3(data) then

			MarkVerified(file)

			return (getcustomasset or getsynasset)(file)

		end

	end



	-- server trước, GitHub dự phòng

	local data = (asset and FetchAudio(SERVER .. "/m/asset/" .. asset)) or FetchAudio(soundgit)

	if data then

		writefile(file, data)

		MarkVerified(file)

		return (getcustomasset or getsynasset)(file)

	end



	warn("[GitAud] Không tải được âm thanh: " .. tostring(soundgit))

	return ""

end



local function GitAud(soundgit, filename, asset)

	while Loading[filename] do task.wait() end

	if Loaded[filename] then return Loaded[filename] end



	Loading[filename] = true

	local ok, id = pcall(LoadAudio, soundgit, filename, asset)

	Loading[filename] = nil



	if not ok then

		warn("[GitAud] " .. tostring(id))

		return ""

	end

	if id ~= "" then Loaded[filename] = id end

	return id

end



local RAW1 = "https://github.com/8j1n6w3p5r/vojdhdncckoksjdfjjc/raw/refs/heads/main/"

local RAW2 = "https://github.com/lynguyen26031993-design/-u/raw/refs/heads/main/"

local THEME_URL = RAW1 .. "limbo%20ambience%20storm%205.mp3%20(1).mp3?raw=true"

local BOOM_URL = RAW2 .. "RBX5AE5DD518C784E99ADDB726A77ACB606.mp3.mp3?raw=true"

local DEATH_URL = RAW2 .. "Oblivion_Death.mp3?raw=true"



-- tải song song; chỉ chờ 3 file cần ngay

do

	local pending = 2

	for _, a in ipairs({

		{ THEME_URL, "ncksdkmcnfjjfn", "cidijdjnbxh" },

		{ BOOM_URL, "bcslsxjdjnx", "chjsjdjnfnxjsj" },

	}) do

		task.spawn(function()

			GitAud(a[1], a[2], a[3])

			pending -= 1

		end)

	end

	task.spawn(GitAud, DEATH_URL, "klakx", "limbo_death")

	while pending > 0 do task.wait() end

end



local function GetGitSound(GithubSnd, SoundName)

	local file = SoundName .. ".ogg"

	local usable = false



	-- cache đã có và hợp lệ thì dùng luôn (chấp nhận ogg hoặc mp3 để không loại nhầm)

	if isfile(file) then

		local ok, data = pcall(readfile, file)

		usable = ok and (isOgg(data) or isMp3(data))

	end



	-- cache không dùng được thì tải lại, chỉ lưu khi đúng là âm thanh

	if not usable then

		local ok, data = pcall(game.HttpGet, game, GithubSnd)

		if ok and (isOgg(data) or isMp3(data)) then

			writefile(file, data)

			usable = true

		else

			warn("[GetGitSound] Không tải được âm thanh: " .. SoundName .. " (" .. tostring(GithubSnd) .. ")")

		end

	end



	local sound = Instance.new("Sound")

	sound.SoundId = usable and (getcustomasset or getsynasset)(file) or ""

	return sound

end





function CustomGitSound(soundlink, volume, distance, filename, soundName, parent, looped, mode, emitter)

	local sound = Instance.new("Sound")



	sound.SoundId = GitAud(soundlink, filename)

	sound.Parent = parent or workspace



	sound.Volume = volume or 1



	sound.RollOffMaxDistance = distance or 100

	sound.RollOffMinDistance = 5



	if mode then

		sound.RollOffMode = mode

	end



	sound.EmitterSize = emitter or 100000



	sound.PlaybackSpeed = 1

	sound.Name = soundName or "bgtheme"

	sound.Looped = looped or false



	return sound

end



local CreatedLights = {}

local NeonOriginalColors = {}

local LightStandMap = {}

local LightOriginalColors = {}



local LightStandOriginalColors = {}

local LightStandNeons = {}



local DimNeonColor = Color3.fromRGB(127, 105, 92)

local WindowParticles = {}

local ParticleOriginalColors = {}

local FixtureLights = {}

local FixtureLightOriginalColors = {}

local ThemeEndedCount = 0

local RoomConnection

local BarDestroyed = false



local TweenService = game:GetService("TweenService")

local LocalPlayer = game.Players.LocalPlayer



local t2 = {

	BarColor = Color3.fromRGB(206,177,34),

	BarBackground = Color3.fromRGB(26,26,4)

}



local NeonParts = {}



local function ProcessLightStands(room)

	for _, stand in ipairs(room:GetDescendants()) do

		if stand:IsA("Model") and (stand.Name == "LightStand" or stand.Name == "Chandelier") then

			for _, obj in ipairs(stand:GetDescendants()) do

				if obj:IsA("BasePart") and obj.Name == "Neon" then

					if not LightStandOriginalColors[obj] then

						LightStandOriginalColors[obj] = obj.Color

						LightStandNeons[#LightStandNeons + 1] = obj

					end



					TweenService:Create(

						obj,

						TweenInfo.new(

							0.8,

							Enum.EasingStyle.Quad,

							Enum.EasingDirection.Out

						),

						{

							Color = DimNeonColor

						}

					):Play()



				elseif obj:IsA("PointLight") then

					if not LightStandOriginalColors[obj] then

						LightStandOriginalColors[obj] = obj.Color

					end



					TweenService:Create(

						obj,

						TweenInfo.new(

							0.8,

							Enum.EasingStyle.Quad,

							Enum.EasingDirection.Out

						),

						{

							Color = DimNeonColor

						}

					):Play()

				end

			end

		end

	end

end



local LimboBar = Instance.new("ScreenGui")

LimboBar.Name = "LimboBar"

LimboBar.ResetOnSpawn = false

LimboBar.IgnoreGuiInset = true

LimboBar.DisplayOrder = 12

LimboBar.Parent = LocalPlayer:WaitForChild("PlayerGui")





local Holder = Instance.new("Frame")

Holder.Name = "Holder"

Holder.AnchorPoint = Vector2.new(0, 0.5)

Holder.Position = UDim2.new(-0.12, 0, 0.5, 0)

Holder.Size = UDim2.new(0, 22, 0.55, 0)

Holder.BackgroundColor3 = t2.BarBackground

Holder.BackgroundTransparency = 0.3

Holder.BorderSizePixel = 0

Holder.Parent = LimboBar





local UICorner = Instance.new("UICorner")

UICorner.CornerRadius = UDim.new(0, 6)

UICorner.Parent = Holder





local UIStroke = Instance.new("UIStroke")

UIStroke.Color = t2.BarColor

UIStroke.Thickness = 2

UIStroke.Parent = Holder





local UIPadding = Instance.new("UIPadding")

UIPadding.PaddingBottom = UDim.new(0,3)

UIPadding.PaddingTop = UDim.new(0,3)

UIPadding.PaddingLeft = UDim.new(0,3)

UIPadding.PaddingRight = UDim.new(0,3)

UIPadding.Parent = Holder





local Fill = Instance.new("Frame")

Fill.Name = "Fill"

Fill.AnchorPoint = Vector2.new(0.5,1)

Fill.Position = UDim2.new(0.5,0,1,0)

Fill.Size = UDim2.new(1,0,0,0)

Fill.BackgroundColor3 = t2.BarColor

Fill.BorderSizePixel = 0

Fill.Parent = Holder





local UICorner2 = Instance.new("UICorner")

UICorner2.CornerRadius = UDim.new(0,5)

UICorner2.Parent = Fill



local OverlayTween





TweenService:Create(

	Holder,

	TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),

	{

		Position = UDim2.new(0, 18, 0.5, 0)

	}

):Play()



-- ===== Trang trí 2027 =====

local Update2027

do

	local GOLD = Color3.fromRGB(255,205,55)

	local LIGHT = Color3.fromRGB(255,250,205)

	local shine = ColorSequence.new({

		ColorSequenceKeypoint.new(0, GOLD),

		ColorSequenceKeypoint.new(0.5, LIGHT),

		ColorSequenceKeypoint.new(1, GOLD)

	})



	local function Loop(obj, time, goal, reverses)

		TweenService:Create(

			obj,

			TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, reverses),

			goal

		):Play()

	end



	local function Text(text, size, position, boxSize)

		local label = Instance.new("TextLabel")

		label.BackgroundTransparency = 1

		label.AnchorPoint = Vector2.new(0.5,0.5)

		label.Position = position

		label.Size = boxSize

		label.Font = Enum.Font.FredokaOne

		label.Text = text

		label.TextSize = size

		label.TextColor3 = Color3.new(1,1,1)

		label.ZIndex = 5

		label.Parent = Holder



		local stroke = Instance.new("UIStroke")

		stroke.Color = Color3.fromRGB(90,50,0)

		stroke.Thickness = 1.5

		stroke.Parent = label



		local gradient = Instance.new("UIGradient")

		gradient.Color = ColorSequence.new(LIGHT, GOLD)

		gradient.Rotation = 90

		gradient.Parent = label



		return label

	end



	-- chữ 2027 trên đầu thanh

	local Title = Text("2027", 19, UDim2.new(0.5,0,0,-18), UDim2.new(0,54,0,24))

	local Scale = Instance.new("UIScale")

	Scale.Parent = Title



	-- 2 ngôi sao lấp lánh

	local star1 = Text("✦", 13, UDim2.new(1,11,0,-34), UDim2.new(0,14,0,14))

	local star2 = Text("✦", 9, UDim2.new(0,-9,0,-31), UDim2.new(0,10,0,10))

	Loop(star1, 0.7, {TextTransparency = 0.8, Rotation = 90}, true)

	Loop(star2, 0.45, {TextTransparency = 0.8, Rotation = -90}, true)



	-- vệt sáng chạy dọc phần đầy

	Fill.BackgroundColor3 = Color3.new(1,1,1)

	local fillShine = Instance.new("UIGradient")

	fillShine.Color = shine

	fillShine.Rotation = 90

	fillShine.Offset = Vector2.new(0,1)

	fillShine.Parent = Fill

	Loop(fillShine, 1.6, {Offset = Vector2.new(0,-1)}, false)



	-- viền vàng xoay

	UIStroke.Color = Color3.new(1,1,1)

	local strokeShine = Instance.new("UIGradient")

	strokeShine.Color = shine

	strokeShine.Parent = UIStroke

	TweenService:Create(

		strokeShine,

		TweenInfo.new(2.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1),

		{Rotation = 360}

	):Play()



	-- vạch mốc 25 / 50 / 75%

	for _, p in ipairs({0.25, 0.5, 0.75}) do

		local tickMark = Instance.new("Frame")

		tickMark.AnchorPoint = Vector2.new(0.5,0.5)

		tickMark.Position = UDim2.new(0.5,0,1 - p,0)

		tickMark.Size = UDim2.new(0.6,0,0,1)

		tickMark.BackgroundColor3 = LIGHT

		tickMark.BackgroundTransparency = 0.4

		tickMark.BorderSizePixel = 0

		tickMark.ZIndex = 3

		tickMark.Parent = Holder

	end



	-- pop: 0.04s phồng + 0.04s xẹp, kịp mỗi 1% kể cả khi thanh tăng nhanh

	local pop = TweenService:Create(

		Scale,

		TweenInfo.new(0.04, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),

		{Scale = 1.55}

	)

	local lastPercent = 0



	Update2027 = function(progress)

		local percent = math.floor(progress)

		if percent > lastPercent then

			pop:Cancel()

			Scale.Scale = 1

			pop:Play()

		end

		lastPercent = percent

	end

end



local function TweenBarPercent(percent, speed)

	percent = math.clamp(percent, 0, 100)



	TweenService:Create(

		Fill,

		TweenInfo.new(

			speed or 0.5,

			Enum.EasingStyle.Quint,

			Enum.EasingDirection.Out

		),

		{

			Size = UDim2.new(1, 0, percent / 100, 0)

		}

	):Play()

end



local MaxBar = 100

local StormProgress = 0



local BarDecayDelay = 10

local BarDecaySpeed = 2.35

local BarStableTime = 0

local BarDecaying = false

local LastBarProgress = 0





-- cộng tiến trình vào LimboBar có sẵn (RenderStepped lo phần hiển thị / chết)

local function AddBar(amount)

	if BarDestroyed then return end

	StormProgress = math.min(MaxBar, StormProgress + amount)

	BarStableTime = 0

	BarDecaying = false

end



local rooms = workspace:FindFirstChild("CurrentRooms")

CustomGitSound(

	THEME_URL,

	0, -- bản gốc tắt tiếng, chỉ dùng để canh thời gian

	10000000,

	"ncksdkmcnfjjfn",

	"Theme",

	workspace,

	false,

	Enum.RollOffMode.Linear,

	10

)



local Shutdown = false



local BlaBoom = CustomGitSound(

	"https://github.com/lynguyen26031993-design/-u/raw/refs/heads/main/RBX5AE5DD518C784E99ADDB726A77ACB606.mp3.mp3",

	2,

	10000000,

	"bcslsxjdjnx",

	"BlaBoom",

	workspace,

	false,

	Enum.RollOffMode.Linear,

	10

)



local BlaBoomPlaying = false

local BlaBoomCooldown = math.random(20, 30)

local BlaBoomCooldownRunning = false



local function CanBlaBoomPlay()

	local char = LocalPlayer.Character

	local hrp = char and char:FindFirstChild("HumanoidRootPart")



	if not hrp or not rooms then

		return false

	end



	return char:GetAttribute("Hiding") ~= true

end



local T0 -- mốc bắt đầu chung

local BoomRng, NeonRng



local function WaitUntil(t)

	local d = T0 + t - workspace:GetServerTimeNow()

	if d > 0 then task.wait(d) end

end



task.spawn(function()

while not T0 do task.wait() end

	while not Shutdown do

		local allowed = CanBlaBoomPlay()



		if BlaBoomPlaying then

			if allowed then

				if BlaBoom.IsPaused then

					BlaBoom:Resume()

				end

			else

				if BlaBoom.IsPlaying then

					BlaBoom:Pause()

				end

			end

		else

			if allowed then

				BlaBoomCooldownRunning = true

				BlaBoomCooldown -= 0.1



				if BlaBoomCooldown <= 0 then

					BlaBoomCooldown = 0

					BlaBoomPlaying = true

					BlaBoomCooldownRunning = false

BlaBoom.Volume = 0

					BlaBoom:Play()

				

					

					CameraShake:ShakeOnce(

	10,

	20,

	0.1,

	2

)



					BlaBoom.Ended:Once(function()

						if Shutdown then

							return

						end



						BlaBoomPlaying = false

						BlaBoomCooldown = BoomRng:NextInteger(20, 30)

						BlaBoomCooldownRunning = true

					end)

				end

			else

				BlaBoomCooldownRunning = false

			end

		end



		task.wait(0.1)

	end

end)



local theme



repeat

	theme = workspace:FindFirstChild("Theme")

	task.wait()

until theme



if not theme.IsLoaded then

	theme.Loaded:Wait()

end



local function GetSeed()

	local url = SERVER .. "/m/sync?key=limbo&room=" .. HttpService:UrlEncode(game.JobId)

		.. "&by=" .. LocalPlayer.UserId

	for _ = 1, 3 do

		local done, ok, data = false, false, nil

		task.spawn(function()

			ok, data = pcall(function()

				return HttpService:JSONDecode(game:HttpGet(url))

			end)

			done = true

		end)

		local deadline = os.clock() + 10 -- không treo vô hạn khi server ngủ

		while not done and os.clock() < deadline do task.wait() end

		if ok and type(data) == "table" and data.seed then return data.seed end

		task.wait(1)

	end

	warn("[Limbo] Không sync được, chạy riêng")

	return math.random(1, 2147483000)

end



local Seed = GetSeed()

BoomRng = Random.new(Seed + 1)

NeonRng = Random.new(Seed + 4)

BlaBoomCooldown = BoomRng:NextInteger(20, 30)



local ThemeEndMode = Random.new(Seed):NextInteger(1, 3)

local ThemeSecondPlayed = false

local ThemeShutdownScheduled = false



T0 = workspace:GetServerTimeNow()

theme:Play()



local function TweenFade() 

	local tween = TweenService:Create(

		Holder,

		TweenInfo.new(

			0.6,

			Enum.EasingStyle.Quint,

			Enum.EasingDirection.Out

		),

		{

			Position = UDim2.new(-0.12,0,0.5,0)

		}

	)

	

	tween:Play() 

	

	tween.Completed:Wait()



	if LimboBar then

		LimboBar:Destroy()

	end

end



local ThemeClones = {}

local SkyboxSounds = {}



local function ReplayThemeClones()

	for i = #ThemeClones, 1, -1 do

		local sound = ThemeClones[i]

		if sound.Parent then

			sound.TimePosition = 0

			sound:Play()

		else

			table.remove(ThemeClones, i) -- phòng đã bị xoá

		end

	end

end



-- ===== PathfindingSystem (bọc PathfindingService) =====

local PathfindingSystem = {}

do

	local PathfindingService = game:GetService("PathfindingService")

	local active = 0



	function PathfindingSystem.CanCompute()

		return active < 3 -- tối đa 3 lượt tính cùng lúc

	end



	-- trả về danh sách điểm trên mặt đất, hoặc nil (hàm này yield)

	function PathfindingSystem.Compute(from, to)

		active += 1

		local ok, result = pcall(function()

			local path = PathfindingService:CreatePath({

				AgentRadius = 2.2,

				AgentHeight = 5,

				AgentCanJump = true,

				WaypointSpacing = 4

			})

			path:ComputeAsync(from, to)

			if path.Status ~= Enum.PathStatus.Success then return nil end

			local points = {}

			for i, wp in ipairs(path:GetWaypoints()) do

				if i > 1 then points[#points + 1] = wp.Position end

			end

			return points

		end)

		active -= 1

		return ok and result or nil

	end

end



-- ===== Golden Wandering Orbs =====

local Orbs = (function()

	local SPEED = 8

	local RADIUS = 2

	local HOVER = 4.5

	local SPAWN_EVERY = 3

		local MAX_PER_ROOM = 7

	-- muốn đổi âm thanh thì sửa Id ở đây
	local SOUNDS = {
		Spawn  = { Id = "rbxassetid://138901535589496", Volume = 0.6, Speed = 0.7, Range = 40 },
		Hum    = { Id = "rbxassetid://109924756554836", Volume = 0.25, Speed = 0.45, Range = 30, Looped = true },
		Alert  = { Id = "rbxassetid://126930990784504", Volume = 1, Speed = 1.8, Range = 70 },
		Boom   = { Id = "rbxassetid://131794614393147", Volume = 2, Speed = 1.5, Range = 70 },
				Ascend = { Id = "rbxassetid://9125805579", Volume = 0.6, Speed = 1.6, Range = 40 },
	}
	local DETECT_RANGE = 45

	local LOSE_RANGE = 90

	local MEMORY = 5 -- giây còn đuổi sau khi mất tầm nhìn

	local SEPARATION = 7

	local GOLD = Color3.fromRGB(255,196,40)

	local LIGHT = Color3.fromRGB(255,240,160)

	local UP = Vector3.new(0,1,0)



	local RunService = game:GetService("RunService")

	local Debris = game:GetService("Debris")

	local LatestRoom = ReplicatedStorage:WaitForChild("GameData"):WaitForChild("LatestRoom")



	local list = {}

	local rng = Random.new()

	local folder, connection

	local started, stopped = false, false

	local accumulator = 0

	local playerRoom

	local skyboxCache = setmetatable({}, { __mode = "k" })



	local params = RaycastParams.new()

	params.FilterType = Enum.RaycastFilterType.Exclude

	params.RespectCanCollide = true

	params.IgnoreWater = true



	local roomParams = RaycastParams.new()

	roomParams.FilterType = Enum.RaycastFilterType.Include

	roomParams.FilterDescendantsInstances = { rooms }



	local overlap = OverlapParams.new()

	overlap.FilterType = Enum.RaycastFilterType.Exclude

	overlap.RespectCanCollide = true



	local function Flat(v)

		return Vector3.new(v.X, 0, v.Z)

	end



	-- dùng lại cách nhận diện Skybox có sẵn (GetSkyboxes)

	local function HasSkybox(room)

		local cached = skyboxCache[room]

		if cached and (cached.value or os.clock() - cached.time < 2) then

			return cached.value

		end

		local value = false

		for _, obj in ipairs(room:GetDescendants()) do

			if obj:IsA("Model") and (obj.Name == "Windows" or obj.Name == "Window" or obj.Name == "Window_Tall") then

				if #GetSkyboxes(obj) > 0 then

					value = true

					break

				end

			end

		end

		skyboxCache[room] = { value = value, time = os.clock() }

		return value

	end



	local function RoomBelow(position)

		local result = workspace:Raycast(position, Vector3.new(0,-40,0), roomParams)

		local current = result and result.Instance

		while current and current.Parent ~= rooms do

			current = current.Parent

		end

		return current

	end



	-- quy Floor (kể cả bị xoay) về tâm, 2 trục ngang và mặt trên

	local function FloorInfo(part)

		local cf, size = part.CFrame, part.Size

		local axes = {

			{ cf.RightVector, size.X / 2 },

			{ cf.UpVector, size.Y / 2 },

			{ cf.LookVector, size.Z / 2 }

		}

		table.sort(axes, function(a, b)

			return math.abs(a[1].Y) > math.abs(b[1].Y)

		end)

		local up, u, v = axes[1], axes[2], axes[3]

		if u[2] <= RADIUS + 0.5 or v[2] <= RADIUS + 0.5 then return nil end

		return {

			part = part,

			center = part.Position,

			top = part.Position.Y + up[2],

			u = Flat(u[1]).Unit, hu = u[2] - RADIUS,

			v = Flat(v[1]).Unit, hv = v[2] - RADIUS

		}

	end



	local function Clamp(floor, position)

		local offset = Flat(position - floor.center)

		local a = math.clamp(offset:Dot(floor.u), -floor.hu, floor.hu)

		local b = math.clamp(offset:Dot(floor.v), -floor.hv, floor.hv)

		local p = floor.center + floor.u * a + floor.v * b

		return Vector3.new(p.X, position.Y, p.Z)

	end



	local function IsInside(floor, position)

		return Flat(Clamp(floor, position) - position).Magnitude < 0.05

	end



	local function RandomPoint(floor)

		local p = floor.center

			+ floor.u * rng:NextNumber(-floor.hu, floor.hu)

			+ floor.v * rng:NextNumber(-floor.hv, floor.hv)

		return Vector3.new(p.X, floor.top + HOVER, p.Z)

	end



	local function IsFree(position)

		return #workspace:GetPartBoundsInRadius(position, RADIUS, overlap) == 0

	end



	local function GroundBelow(position)

		local result = workspace:Raycast(position, Vector3.new(0,-30,0), params)

		return result and result.Position or (position - Vector3.new(0, HOVER, 0))

	end



	local function RefreshFilters()

		local ignore = { folder }

		if LocalPlayer.Character then ignore[2] = LocalPlayer.Character end

		params.FilterDescendantsInstances = ignore

		overlap.FilterDescendantsInstances = ignore

	end



	local function CanSee(from, char, hrp)

		local head = char:FindFirstChild("Head")

		if not workspace:Raycast(from, hrp.Position - from, params) then return true end

		return head ~= nil and not workspace:Raycast(from, head.Position - from, params)

	end



	local function Create(className, properties)

		local object = Instance.new(className)

		for key, value in pairs(properties) do

			object[key] = value

		end

		return object

	end

	
		local function PlaySound(key, parent)
		local s = SOUNDS[key]
		local sound = Create("Sound", {
			Name = "Orb" .. key, SoundId = s.Id, Volume = s.Volume,
			PlaybackSpeed = s.Speed, Looped = s.Looped or false,
			RollOffMode = Enum.RollOffMode.Linear,
			RollOffMinDistance = 5, RollOffMaxDistance = s.Range,
			Parent = parent
		})
		sound:Play()
		return sound
	end

	local function CountOrbs(room)
		local count = 0
		for _, o in ipairs(list) do
			if o.room == room and o.state ~= "ASCEND" then
				count += 1
			end
		end
		return count
	end


		local function Spawn(room)
		if CountOrbs(room) >= MAX_PER_ROOM then return end
		local parts = room:FindFirstChild("Parts")
		if not parts or not HasSkybox(room) then return end


		local floors = {}

		for _, obj in ipairs(parts:GetDescendants()) do

			if obj:IsA("BasePart") and obj.Name == "Floor" then

				local info = FloorInfo(obj)

				if info then floors[#floors + 1] = info end

			end

		end

		if #floors == 0 then return end



		local floor = floors[rng:NextInteger(1, #floors)]

		local position

		for _ = 1, 10 do

			local try = RandomPoint(floor)

			local clear = IsFree(try)

			for _, other in ipairs(list) do

				if (other.position - try).Magnitude < RADIUS * 2 + 0.5 then clear = false end

			end

			if clear then

				position = try

				break

			end

		end

		if not position then return end



		local part = Create("Part", {

			Name = "GoldenOrb", Shape = Enum.PartType.Ball,

			Size = Vector3.new(4,4,4), Material = Enum.Material.Neon, Color = GOLD,

			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,

			CastShadow = false, Transparency = 1, CFrame = CFrame.new(position)

		})

		local light = Create("PointLight", { Color = GOLD, Range = 14, Brightness = 1, Parent = part })

		local aura = Create("ParticleEmitter", {

			Color = ColorSequence.new(LIGHT, GOLD), LightEmission = 0.8,

			Rate = 8, Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(0.3, 1.2),

			SpreadAngle = Vector2.new(180,180),

			Size = NumberSequence.new({

				NumberSequenceKeypoint.new(0, 0.5),

				NumberSequenceKeypoint.new(1, 0)

			}),

			Transparency = NumberSequence.new(0.3, 1), Parent = part

		})

		local sparks = Create("ParticleEmitter", {

			Color = ColorSequence.new(LIGHT), LightEmission = 1, Rate = 0,

			Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(5, 9),

			SpreadAngle = Vector2.new(180,180), Size = NumberSequence.new(0.18, 0), Parent = part

		})

		local a0 = Create("Attachment", { Position = Vector3.new(0,1,0), Parent = part })

		local a1 = Create("Attachment", { Position = Vector3.new(0,-1,0), Parent = part })

		local trail = Create("Trail", {

			Attachment0 = a0, Attachment1 = a1, Lifetime = 0.6, LightEmission = 0.8,

			Color = ColorSequence.new(LIGHT, GOLD), Transparency = NumberSequence.new(0.4, 1),

			WidthScale = NumberSequence.new(1, 0), Parent = part

		})

		local ring = Create("CylinderHandleAdornment", {

			Adornee = part, Radius = 2.8, InnerRadius = 2.6, Height = 0.08,

			CFrame = CFrame.Angles(math.pi / 2, 0, 0),

			Color3 = LIGHT, Transparency = 0.5, Parent = part

		})

		part.Parent = folder

				PlaySound("Spawn", part)
		PlaySound("Hum", part)
		TweenService:Create(part, TweenInfo.new(0.6), { Transparency = 0.15 }):Play()



		list[#list + 1] = {

			part = part, light = light, aura = aura, sparks = sparks, trail = trail, ring = ring,

			room = room, floor = floor, position = position, velocity = Vector3.zero,

			state = "WANDER", target = nil, destination = nil,

			path = nil, index = 1, computing = false, request = 0,

			nextPath = 0, nextSense = 0, lastSeen = 0, pauseUntil = 0,

			inside = true, progressAt = os.clock(), progressPos = position,

			seed = rng:NextNumber(0, 1000), tilt = CFrame.identity,

			nextSpark = os.clock() + rng:NextNumber(1, 3)

		}

	end



	local function ClearPath(o)

		o.request += 1 -- huỷ kết quả path đang tính

		o.path, o.destination, o.index = nil, nil, 1

	end



	local function RequestPath(o, destination)

		if o.computing or not PathfindingSystem.CanCompute() then return end

		o.computing = true

		o.request += 1

		local id = o.request

		local from = GroundBelow(o.position)

		local to = GroundBelow(destination)

		task.spawn(function()

			local points = PathfindingSystem.Compute(from, to)

			o.computing = false

			if id ~= o.request or stopped or not o.part.Parent then return end

			if points and #points > 0 then

				o.path, o.index, o.destination = points, 1, destination

			else

				o.path = nil

				-- không có đường: chỉ bay thẳng khi thật sự không bị chắn

				local blocked = workspace:Raycast(o.position, destination - o.position, params)

				o.destination = (not blocked) and destination or nil

			end

		end)

	end



	local function Explode(position)

		local core = Create("Part", {

			Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = LIGHT,

			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,

			Size = Vector3.new(2,2,2), Transparency = 0.2, CFrame = CFrame.new(position),

			Parent = folder

		})

		local burst = Create("ParticleEmitter", {

			Color = ColorSequence.new(LIGHT, GOLD), LightEmission = 1, Rate = 0,

			Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(10, 22),

			SpreadAngle = Vector2.new(180,180), Drag = 3,

			Size = NumberSequence.new(0.8, 0), Parent = core

		})

		burst:Emit(40)

		TweenService:Create(core, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {

			Size = Vector3.new(11,11,11), Transparency = 1

		}):Play()

				PlaySound("Boom", core)
		Debris:AddItem(core, 2)
		CameraShake:ShakeOnce(6, 12, 0.05, 0.5)

	end



	local function Remove(index)

		local o = table.remove(list, index)

		ClearPath(o)

		o.part:Destroy()

	end



	local function Think(o, now, char, hrp, alive)

		-- phát hiện / huỷ đuổi

		if now >= o.nextSense or (not alive and o.state == "CHASE") then

			o.nextSense = now + 0.15

			local allowed = alive and playerRoom ~= nil and HasSkybox(playerRoom)

				and not char:GetAttribute("Hiding")



			if allowed then

				local distance = (hrp.Position - o.position).Magnitude

				local range = o.state == "CHASE" and LOSE_RANGE or DETECT_RANGE

				if distance <= range and CanSee(o.position, char, hrp) then

					o.lastSeen = now

										if o.state ~= "CHASE" then
						ClearPath(o)
						o.state, o.nextPath = "CHASE", 0
						if now >= (o.nextAlert or 0) then
							PlaySound("Alert", o.part).Ended:Once(function() end)
							o.nextAlert = now + 4
						end
					end
				end

			end



			if o.state == "CHASE" and (not allowed or now - o.lastSeen > MEMORY

				or (hrp.Position - o.position).Magnitude > LOSE_RANGE) then

				ClearPath(o)

				o.state, o.target, o.inside = "WANDER", nil, false

				o.nextPath = 0

			end

		end



		if o.state == "CHASE" and alive then

			o.target = hrp.Position

			if now >= o.nextPath then

				local direct = (hrp.Position - o.position).Magnitude < 14

					and not workspace:Spherecast(o.position, RADIUS * 0.8, hrp.Position - o.position, params)

				if direct then

					ClearPath(o)

					o.destination = hrp.Position

					o.nextPath = now + 0.15

				else

					-- mỗi cầu nhắm lệch một chút để không dồn vào 1 chỗ

					local angle = o.seed + now * 0.3

					RequestPath(o, hrp.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 2)

					o.nextPath = now + 0.6 + rng:NextNumber(0, 0.3)

				end

			end

		else

			if not o.inside and IsInside(o.floor, o.position) then o.inside = true end

			if now >= o.nextPath and now >= o.pauseUntil and not o.destination and not o.computing then

				local point = RandomPoint(o.floor)

				if IsFree(point) then RequestPath(o, point) end

				o.nextPath = now + 0.5

			end

		end



		-- kẹt quá lâu thì tính lại

		if now - o.progressAt > 2 then

			if (o.position - o.progressPos).Magnitude < 1 then

				ClearPath(o)

				o.nextPath = 0

			end

			o.progressAt, o.progressPos = now, o.position

		end

	end



	local function Steer(o, now)

		local goal, final



		if o.path then

			local point = o.path[o.index]

			while point and Flat(point - o.position).Magnitude < 2.5 do

				o.index += 1

				point = o.path[o.index]

			end

			if point then

				goal = point + Vector3.new(0, HOVER, 0)

				final = o.index == #o.path

			else

				o.path = nil

				if o.state ~= "CHASE" then

					o.destination = nil

					o.pauseUntil = now + rng:NextNumber(0, 0.8)

				end

			end

		elseif o.destination then

			goal, final = o.destination, true

			if o.state ~= "CHASE" and Flat(goal - o.position).Magnitude < 1.5 then

				o.destination = nil

			end

		end



		-- khi đang đuổi và đã gần thì hạ xuống ngang người chơi

		if o.state == "CHASE" and o.target and (o.target - o.position).Magnitude < 12 then

			if goal then

				goal = Vector3.new(goal.X, o.target.Y, goal.Z)

			end

		end



		local desired = Vector3.zero

		if goal then

			local offset = goal - o.position

			local distance = offset.Magnitude

			if distance > 0.1 then

				local speed = SPEED

				if final and o.state ~= "CHASE" then

					speed *= math.clamp(distance / 6, 0.3, 1)

				end

				local direction = offset.Unit

				-- quỹ đạo uốn lượn nhẹ

				local side = direction:Cross(UP)

				direction += side * (math.noise(o.seed, now * 0.7) * 0.7)

				desired = direction.Unit * speed

			end

		end



		-- tách đàn: luôn lách cùng một phía để không giằng co

		for _, other in ipairs(list) do

			if other ~= o then

				local away = o.position - other.position

				local distance = away.Magnitude

				if distance < SEPARATION and distance > 0.01 then

					local push = (SEPARATION - distance) / (SEPARATION - RADIUS * 2)

					desired += away.Unit * push * 6 + away.Unit:Cross(UP) * push * 2.5

				end

			end

		end



		if desired.Magnitude > SPEED then desired = desired.Unit * SPEED end

		return desired

	end



	local function Move(o, dt, now)

		local desired = Steer(o, now)

		local previousVelocity = o.velocity

		o.velocity = o.velocity:Lerp(desired, 1 - math.exp(-3.5 * dt))



		local step = o.velocity * dt

		if step.Magnitude > 0.001 then

			local hit = workspace:Spherecast(o.position, RADIUS * 0.85, step + step.Unit * 0.4, params)

			if hit then

				local normal = hit.Normal

				o.velocity -= normal * math.min(0, o.velocity:Dot(normal))

				step = o.velocity * dt

				if workspace:Spherecast(o.position, RADIUS * 0.85, step, params) then

					step = Vector3.zero

				end

			end

		end



		local nextPosition = o.position + step

		if o.state == "CHASE" then

			local room = RoomBelow(nextPosition)

			if room and not HasSkybox(room) then

				nextPosition, o.velocity = o.position, Vector3.zero

			end

		elseif o.inside then

			nextPosition = Clamp(o.floor, nextPosition)

		end

		o.position = nextPosition



		return (o.velocity - previousVelocity) / math.max(dt, 1e-3)

	end



	local function Resolve()

		for i = 1, #list - 1 do

			for j = i + 1, #list do

				local a, b = list[i], list[j]

				if a.state ~= "ASCEND" then

					local offset = a.position - b.position

					local distance = offset.Magnitude

					local minimum = RADIUS * 2 + 0.1

					if distance < minimum then

						local direction = distance > 0.01 and offset.Unit or Vector3.new(1,0,0)

						local push = direction * ((minimum - distance) / 2)

						a.position += push

						b.position -= push

						if a.state ~= "CHASE" and a.inside then a.position = Clamp(a.floor, a.position) end

						if b.state ~= "CHASE" and b.inside then b.position = Clamp(b.floor, b.position) end

					end

				end

			end

		end

	end



	local function Render(o, dt, now, acceleration)

		local bob = math.sin(now * 2.2 + o.seed) * 0.5 + math.noise(now * 0.9, o.seed) * 0.4

		local lean = Vector3.zero

		local flat = Flat(acceleration)

		if flat.Magnitude > 0.1 then

			lean = flat.Unit * math.min(flat.Magnitude / 30, 0.4)

		end

		local goalTilt = CFrame.Angles(lean.Z, 0, -lean.X)

		o.tilt = o.tilt:Lerp(goalTilt, 1 - math.exp(-5 * dt))

		o.part.CFrame = CFrame.new(o.position + Vector3.new(0, bob, 0)) * o.tilt

		o.light.Brightness = 1 + math.sin(now * 4 + o.seed) * 0.35

		if now >= o.nextSpark then

			o.sparks:Emit(rng:NextInteger(3, 6))

			o.nextSpark = now + rng:NextNumber(1.2, 3)

		end

	end



	local function Touches(o, from, hrp)

		local segment = o.part.Position - from

		local length = segment:Dot(segment)

		local t = length > 0 and math.clamp((hrp.Position - from):Dot(segment) / length, 0, 1) or 0

		return (from + segment * t - hrp.Position).Magnitude <= RADIUS + 1.4

	end



	local function UpdateAscend(o, dt)

		o.age += dt

		local alpha = math.clamp(o.age / 3, 0, 1)

		o.position += Vector3.new(0, (2 + 14 * alpha) * dt, 0)

		o.part.CFrame = CFrame.new(o.position) * o.tilt

		o.part.Transparency = 0.15 + 0.85 * alpha

		o.light.Brightness = 1 - alpha

		o.ring.Transparency = 0.5 + 0.5 * alpha

		o.trail.Transparency = NumberSequence.new(0.4 + 0.6 * alpha, 1)

		o.aura.Transparency = NumberSequence.new(0.3 + 0.7 * alpha, 1)

		if alpha > 0.6 then o.aura.Enabled = false end

		return alpha >= 1

	end



	local function Ascend(o)

		if o.state == "ASCEND" then return end

		ClearPath(o)

		o.state, o.target, o.age, o.velocity = "ASCEND", nil, 0, Vector3.zero

				PlaySound("Ascend", o.part)
	end



	local function Step(dt)

		dt = math.min(dt, 0.1)

		local now = os.clock()

		local char = LocalPlayer.Character

		local hrp = char and char:FindFirstChild("HumanoidRootPart")

		local humanoid = char and char:FindFirstChildOfClass("Humanoid")

		local alive = hrp ~= nil and humanoid ~= nil and humanoid.Health > 0 and not BarDestroyed



		RefreshFilters()

		if hrp then

			playerRoom = RoomBelow(hrp.Position) or (playerRoom and playerRoom.Parent and playerRoom) or nil

		end



		for i = #list, 1, -1 do

			local o = list[i]

			if o.state ~= "ASCEND" and not o.floor.part:IsDescendantOf(workspace) then

				Ascend(o) -- phòng bị xoá

			end



			if o.state == "ASCEND" then

				if UpdateAscend(o, dt) then Remove(i) end

			else

				Think(o, now, char, hrp, alive)

				local from = o.part.Position

				local acceleration = Move(o, dt, now)

				Render(o, dt, now, acceleration)



				-- Remove ngay nên mỗi cầu chỉ cộng đúng 1 lần

				if alive and not char:GetAttribute("Hiding") and Touches(o, from, hrp) then

					local position = o.part.Position

					Remove(i)

					Explode(position)

					AddBar(10)

				end

			end

		end



		Resolve()



		if stopped and #list == 0 then

			connection:Disconnect()

			connection = nil

			Debris:AddItem(folder, 2)

				elseif not stopped then
			accumulator += dt
			if accumulator >= SPAWN_EVERY then
				accumulator -= SPAWN_EVERY
				for _, room in ipairs(rooms:GetChildren()) do
					if room:IsA("Model") then
						Spawn(room) -- tự kiểm tra Skybox và giới hạn 7
					end
				end
			end
		end
	end



	return {

		Start = function()

			if started or stopped or not rooms then return end

			started = true

			folder = Create("Folder", { Name = "LimboGoldenOrbs", Parent = workspace })

			connection = RunService.Heartbeat:Connect(Step)

		end,

		Stop = function()

			if stopped then return end

			stopped = true

			for _, o in ipairs(list) do

				Ascend(o)

			end

		end

	}

end)()

-- ===== 2027 Skybox 2D Fireworks =====
local Fireworks = (function()
	local RunService = game:GetService("RunService")

	local IMAGE = "rbxassetid://70643183936196"
	local LAUNCH_ID = "rbxassetid://101176984676433"
	local BOOM_ID = "rbxassetid://100559751053348"

	local MIN_WAIT, MAX_WAIT = 2, 3
	local MAX_PER_ROOM, MAX_TOTAL = 2, 12
	local BURST_TIME = 1.4
	local COLORS = {
		Color3.fromRGB(255,205,55), Color3.fromRGB(255,240,160),
		Color3.fromRGB(255,170,30), Color3.fromRGB(255,255,225)
	}

	local rng = Random.new()
	local active, states = {}, setmetatable({}, { __mode = "k" })
	local folder, connection
	local stopped = false

	local function Create(className, props, parent)
		local obj = Instance.new(className)
		for k, v in pairs(props) do obj[k] = v end
		obj.Parent = parent
		return obj
	end

	local function HasSkybox(room)
		for _, obj in ipairs(room:GetDescendants()) do
			if obj:IsA("Model") and (obj.Name == "Windows" or obj.Name == "Window" or obj.Name == "Window_Tall")
				and #GetSkyboxes(obj) > 0 then
				return true
			end
		end
		return false
	end

	-- trả về điểm xuất phát và độ cao còn trống trong phòng
	local function PickLaunch(room)
		local cf, size = room:GetBoundingBox()
		local hx = size.X / 2 * (size.X < 30 and 1.15 or 0.85)
		local hz = size.Z / 2 * (size.Z < 30 and 1.15 or 0.85)

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { room }
		params.RespectCanCollide = true

		local position, floorY
		for _ = 1, 6 do
			local p = cf:PointToWorldSpace(Vector3.new(rng:NextNumber(-hx, hx), 0, rng:NextNumber(-hz, hz)))
			local hit = workspace:Raycast(p, Vector3.new(0, -size.Y, 0), params)
			if hit then
				position, floorY = p, hit.Position.Y
				break
			end
		end
		if not position then
			position, floorY = cf.Position, cf.Position.Y - size.Y / 2 + 2
		end

		local start = Vector3.new(position.X, floorY + 2, position.Z)
		local up = workspace:Raycast(start, Vector3.new(0, size.Y, 0), params)
		local top = up and up.Position.Y or (cf.Position.Y + size.Y / 2)
		return start, math.clamp(top - start.Y - 1.5, 6, 30)
	end

	local function Launch(room)
		local start, space = PickLaunch(room)

		local part = Create("Part", {
			Name = "Firework", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1,
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
			CFrame = CFrame.new(start)
		}, folder)

		local gui = Create("BillboardGui", {
			Size = UDim2.fromScale(1.8, 1.8), LightInfluence = 0, MaxDistance = 300
		}, part)
		pcall(function() gui.Brightness = 2 end)

		local sprite = Create("ImageLabel", {
			BackgroundTransparency = 1, Image = IMAGE, ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(1, 1)
		}, gui)

		local trail = Create("ParticleEmitter", {
			Color = ColorSequence.new(COLORS[2], COLORS[3]), LightEmission = 1, Rate = 35,
			Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(0.5, 1.5),
			SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.25, 0),
			Transparency = NumberSequence.new(0.2, 1)
		}, part)

		local whistle = Create("Sound", {
			SoundId = LAUNCH_ID, Volume = 0.35, PlaybackSpeed = rng:NextNumber(0.9, 1.15),
			RollOffMode = Enum.RollOffMode.Linear, RollOffMinDistance = 8, RollOffMaxDistance = 70
		}, part)
		whistle:Play()

		active[#active + 1] = {
			room = room, part = part, gui = gui, sprite = sprite, trail = trail, whistle = whistle,
			start = start,
			finish = start + Vector3.new(
				rng:NextNumber(-1.5, 1.5), space * rng:NextNumber(0.55, 0.75), rng:NextNumber(-1.5, 1.5)),
			duration = rng:NextNumber(1.1, 1.7), age = 0, phase = rng:NextNumber(0, 6),
			radius = math.clamp(space * 0.5, 5, 10) * rng:NextNumber(0.85, 1.2)
		}
	end

	local function Explode(f)
		f.exploded, f.age = true, 0
		f.trail.Enabled = false
		f.sprite:Destroy()
		f.whistle:Stop()

		local booms = 0
		for _, other in ipairs(active) do
			if other.exploded and other.age < 1 then booms += 1 end
		end

		local boom = Create("Sound", {
			SoundId = BOOM_ID, Volume = 0.8 / math.max(1, booms * 0.6),
			PlaybackSpeed = rng:NextNumber(0.9, 1.2), RollOffMode = Enum.RollOffMode.Linear,
			RollOffMinDistance = 10, RollOffMaxDistance = 90
		}, f.part)
		boom:Play()

		f.gui.Size = UDim2.fromScale(f.radius * 2, f.radius * 2)

		local function Dot(color, w, h)
			local dot = Create("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(w, h), BackgroundColor3 = color, BorderSizePixel = 0
			}, f.gui)
			Create("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
			return dot
		end

		f.flash = Dot(COLORS[4], 0.15, 0.15)
		f.sparks = {}
		local count = rng:NextInteger(24, 34)
		local offset = rng:NextNumber(0, math.pi * 2)
		for i = 1, count do
			local angle = offset + i / count * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
			local reach = rng:NextNumber(0.25, 0.44) * (i % 3 == 0 and 0.6 or 1)
			f.sparks[i] = {
				ui = Dot(COLORS[rng:NextInteger(1, #COLORS)], 0.06, 0.012),
				x = math.cos(angle) * reach, y = math.sin(angle) * reach
			}
		end

		f.stars = {}
		for i = 1, 8 do
			f.stars[i] = Create("TextLabel", {
				BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(rng:NextNumber(0.15, 0.85), rng:NextNumber(0.15, 0.85)),
				Size = UDim2.fromScale(0.07, 0.07), TextScaled = true, Text = "✦",
				TextColor3 = COLORS[rng:NextInteger(1, #COLORS)], TextTransparency = 1
			}, f.gui)
		end
	end

	local function Animate(f, dt)
		f.age += dt

		if not f.exploded then
			local p = math.min(f.age / f.duration, 1)
			local eased = 1 - (1 - p) ^ 2
			f.part.CFrame = CFrame.new(f.start:Lerp(f.finish, eased))
			local s = 1.8 - 0.6 * p + math.sin(f.age * 25 + f.phase) * 0.08
			f.gui.Size = UDim2.fromScale(s, s)
			f.sprite.Rotation = math.sin(f.age * 10 + f.phase) * 5
			if p >= 1 then Explode(f) end
			return false
		end

		local p = math.min(f.age / BURST_TIME, 1)
		if p < 1 then
			local spread = 1 - (1 - p) ^ 3
			local fade = math.clamp((p - 0.45) / 0.55, 0, 1)
			local drop = p * p * 0.12

			for _, s in ipairs(f.sparks) do
				local x, y = s.x * spread, s.y * spread + drop
				s.ui.Position = UDim2.fromScale(0.5 + x, 0.5 + y)
				s.ui.Rotation = math.deg(math.atan2(s.y + drop * 2, s.x))
				s.ui.Size = UDim2.fromScale(0.09 * (1 - p) + 0.012, 0.012)
				s.ui.BackgroundTransparency = fade
			end

			local flash = math.min(p / 0.2, 1)
			f.flash.Size = UDim2.fromScale(0.15 + 0.4 * flash, 0.15 + 0.4 * flash)
			f.flash.BackgroundTransparency = 0.2 + 0.8 * flash

			for i, star in ipairs(f.stars) do
				local blink = p > 0.3 and math.abs(math.sin(p * 22 + i)) or 0
				star.TextTransparency = 1 - blink * (1 - fade)
			end
		else
			f.gui.Enabled = false
		end

		return f.age >= 3 -- chờ tiếng nổ phát xong rồi mới xoá
	end

	local function Step(dt)
		dt = math.min(dt, 0.1)
		local now = os.clock()

		for i = #active, 1, -1 do
			local f = active[i]
			if not f.room:IsDescendantOf(workspace) or Animate(f, dt) then
				f.part:Destroy()
				table.remove(active, i)
			end
		end

		if stopped then
			if #active == 0 then
				connection:Disconnect()
				folder:Destroy()
			end
			return
		end

		for _, room in ipairs(rooms:GetChildren()) do
			if room:IsA("Model") then
				local state = states[room]
				if not state then
					state = { nextAt = now + rng:NextNumber(0.3, MAX_WAIT), checkAt = 0 }
					states[room] = state
				end
				if not state.skybox and now >= state.checkAt then
					state.skybox, state.checkAt = HasSkybox(room), now + 2
				end
				if state.skybox and now >= state.nextAt then
					state.nextAt = now + rng:NextNumber(MIN_WAIT, MAX_WAIT)
					local inRoom = 0
					for _, f in ipairs(active) do
						if f.room == room and not f.exploded then inRoom += 1 end
					end
					if inRoom < MAX_PER_ROOM and #active < MAX_TOTAL then
						Launch(room)
					end
				end
			end
		end
	end

	return {
		Start = function()
			if connection or stopped or not rooms then return end
			folder = Create("Folder", { Name = "LimboFireworks" }, workspace)
			connection = RunService.Heartbeat:Connect(Step)
		end,
		Stop = function()
			stopped = true
		end
	}
end)()


local function ShutdownStorm()

	if Shutdown then

		return

	end

	

		WalkSpeedControl = false

	Orbs.Stop()

	

	if ColorCorrection then

	ColorCorrection:Destroy()

end



if Blur then

	Blur:Destroy()

end

	

	if BlaBoom then

	BlaBoom:Stop()

	BlaBoom:Destroy()

	BlaBoom = nil

end



	Shutdown = true

	ENV.LimboRunning = false



	if RenderConnection then

		RenderConnection:Disconnect()

		RenderConnection = nil

	end



	for _, sound in ipairs(ThemeClones) do

		sound:Destroy()

	end

	table.clear(ThemeClones)



	for _, sound in ipairs(SkyboxSounds) do

		sound:Destroy()

	end

	table.clear(SkyboxSounds)

	

	task.spawn(function() 

	CustomGitSound(

	"https://github.com/lynguyen26031993-design/-u/raw/refs/heads/main/RBX5AE5DD518C784E99ADDB726A77ACB606.mp3.mp3?raw=true",

	1.5,

	10000000,

	"bcslsxjdjnx",

	"End",

	workspace,

	false,

	Enum.RollOffMode.Linear,

	10

)



local ended



repeat

	ended = workspace:FindFirstChild("End")

	task.wait()

until ended



ended:Play() 



ended.Ended:Connect(function() 

ended:Destroy() 

end) 

end) 

	

	TweenFade() 



	for _, sound in ipairs(workspace:GetDescendants()) do

		if sound:IsA("Sound") then

			if sound.Name == "Theme" then

				sound:Stop()

				sound:Destroy()

			end

		end

	end



	for _, light in ipairs(CreatedLights) do

		if light and light.Parent then

			light:Destroy()

		end

	end



	for part, color in pairs(NeonOriginalColors) do

		if part and part.Parent then

			part.Color = color

		end

	end



	for light, color in pairs(LightOriginalColors) do

		if light and light.Parent then

			light.Color = color

		end

	end



	for light, color in pairs(FixtureLightOriginalColors) do

		if light and light.Parent then

			TweenService:Create(

				light,

				TweenInfo.new(1, Enum.EasingStyle.Linear),

				{

					Color = color

				}

			):Play()

		end

	end



	for particle, color in pairs(ParticleOriginalColors) do

		if particle and particle.Parent then

			particle.Color = color

		end

	end

	

	for obj, color in pairs(LightStandOriginalColors) do

	if obj and obj.Parent then

		TweenService:Create(

			obj,

			TweenInfo.new(

				0.8,

				Enum.EasingStyle.Quad,

				Enum.EasingDirection.Out

			),

			{

				Color = color

			}

		):Play()

	end

end



	table.clear(CreatedLights)

	table.clear(NeonOriginalColors)

	table.clear(NeonParts)

	table.clear(WindowParticles)

	table.clear(ParticleOriginalColors)

end





theme.Ended:Connect(function()

	if Shutdown then

		return

	end



	ThemeEndedCount += 1



	if ThemeEndedCount == 1 then

		if ThemeEndMode == 1 then

			if RoomConnection then

				RoomConnection:Disconnect()

				RoomConnection = nil

			end



			ShutdownStorm()

			return

		end



		ThemeSecondPlayed = true



		if not theme.IsLoaded then

			theme.Loaded:Wait()

		end



		theme:Play()

		ReplayThemeClones()



		if ThemeEndMode == 2 then

			local length = theme.TimeLength



			if length > 0 then

				task.delay(length / 2, function()

					if Shutdown or ThemeShutdownScheduled then

						return

					end



					ThemeShutdownScheduled = true



					if not Shutdown then

						if RoomConnection then

							RoomConnection:Disconnect()

							RoomConnection = nil

						end



						ShutdownStorm()

					end

				end)

			end

		end



		return

	end



	if ThemeEndedCount == 2 then

		if ThemeEndMode == 3 then

			if Shutdown then

				return

			end



			if RoomConnection then

				RoomConnection:Disconnect()

				RoomConnection = nil

			end



			ShutdownStorm()

		end

	end

end)



if not rooms then

	return

end



local RunService = game:GetService("RunService")

local Players = game:GetService("Players")



local Camera = workspace.CurrentCamera



local function SyncThemeClone(sound)

	if theme.IsPlaying then

		sound.TimePosition = theme.TimePosition

		sound:Play()

	end

end



local function AddThemeToSkybox(skybox)

	if Shutdown or skybox:FindFirstChild("ThemeClone") then return end



	local sound = theme:Clone()

	sound.Name = "ThemeClone"

	sound.Volume = 1.2

	sound.RollOffMode = Enum.RollOffMode.Linear

	sound.RollOffMinDistance = 5

	sound.RollOffMaxDistance = 23

	sound.Parent = skybox



	ThemeClones[#ThemeClones + 1] = sound

	SyncThemeClone(sound)

end



local function AddAmbientToSkybox(skybox)

	if Shutdown or skybox:FindFirstChild("SkyboxSound") then return end



	local sound = Instance.new("Sound")

	sound.Name = "SkyboxSound"

	sound.SoundId = "rbxassetid://1516791621"

	sound.Volume = 1

	sound.RollOffMode = Enum.RollOffMode.Linear

	sound.RollOffMinDistance = 5

	sound.RollOffMaxDistance = 35

	sound.Looped = true

	sound.Parent = skybox

	sound:Play()



	SkyboxSounds[#SkyboxSounds + 1] = sound

end



-- 2. Phần xử lí room (Gộp logic xử lý từng phòng vào 1 hàm)

local function ProcessRoom(room)

	if not room:IsA("Model") then return end



	for _, roomDesc in ipairs(room:GetDescendants()) do

		if roomDesc:IsA("Model") then

			local n = roomDesc.Name



			if n == "Windows" or n == "Window" or n == "Window_Tall" then

				for _, skybox in ipairs(GetSkyboxes(roomDesc)) do

					AddThemeToSkybox(skybox)

					AddAmbientToSkybox(skybox)

				end



				for _, v in ipairs(roomDesc:GetDescendants()) do

					if v:IsA("ParticleEmitter") then

						WindowParticles[#WindowParticles + 1] = v

						ParticleOriginalColors[v] = v.Color



						v.Color = ColorSequence.new(Color3.fromRGB(255,106, 0))

					end

				end



				for _, obj in ipairs(roomDesc:GetDescendants()) do

					if obj:IsA("Light") and obj.Name == "Lightning" then

						local clone2 = obj:Clone()

						clone2.Angle = 80

						clone2.Range = math.huge

						clone2.Brightness = 1

						clone2.Name = "Nono"

						clone2.Color = Color3.fromRGB(255,204, 0)

						clone2.Enabled = true

						clone2.Parent = obj.Parent



						table.insert(CreatedLights, clone2)



						local red = Instance.new("PointLight")

						red.Parent = obj.Parent.Parent.Glass

						red.Color = Color3.fromRGB(255,0,0)



						table.insert(CreatedLights, red)



						clone2:GetPropertyChangedSignal("Brightness"):Connect(function()

							if clone2.Brightness ~= 1 then

								clone2.Brightness = 1

							end

						end)

					end

				end

			end

		end

	end



	local fixtures = room:FindFirstChild("Assets")

		and room.Assets:FindFirstChild("Light_Fixtures", true)



	if fixtures then

		for _, v in ipairs(fixtures:GetDescendants()) do

			if v:IsA("Light") then

				if not FixtureLightOriginalColors[v] then

					FixtureLights[#FixtureLights + 1] = v

					FixtureLightOriginalColors[v] = v.Color

				end

			end

		end



		for _, obj in ipairs(fixtures:GetDescendants()) do

			if obj:IsA("BasePart") and obj.Material == Enum.Material.Neon then

				if not NeonOriginalColors[obj] then

					table.insert(NeonParts, obj)

					NeonOriginalColors[obj] = obj.Color



					local current = obj

					local stand



					while current do

						if current:IsA("Model")

							and (current.Name == "LightStand" or current.Name == "LightStands") then

							stand = current

							break

						end



						current = current.Parent

					end



					if stand then

						local lights = {}



						for _, v in ipairs(stand:GetDescendants()) do

							if v:IsA("Light") then

								lights[#lights + 1] = v



								if not LightOriginalColors[v] then

									LightOriginalColors[v] = v.Color

								end

							end

						end



						LightStandMap[obj] = lights

					end

				end

			end

		end

	end



end



local function InitializeRooms()

	for _, room in ipairs(rooms:GetChildren()) do

		ProcessRoom(room)

		ProcessLightStands(room)

	end

end



InitializeRooms()

Orbs.Start()



local Module_Events

local function FlickerRooms()

	if Shutdown then return end

	local ok, err = pcall(function()

		Module_Events = Module_Events or require(ReplicatedStorage.ModulesClient.Module_Events)

		for _, room in ipairs(rooms:GetChildren()) do

			if room:IsA("Model") then

				task.spawn(Module_Events.flicker, room, 1)

			end

		end

	end)

	if not ok then warn("[Limbo] flicker: " .. tostring(err)) end

end



task.spawn(function()

	local t = 0

	while not Shutdown do

		t += NeonRng:NextInteger(2, 5)

		WaitUntil(t)

		if Shutdown then break end



		-- sắp xếp theo vị trí để mọi client chọn cùng đèn

		local sorted = {}

		for _, p in ipairs(NeonParts) do

			if p.Parent then table.insert(sorted, p) end

		end

		table.sort(sorted, function(a, b)

			local x, y = a.Position, b.Position

			if x.X ~= y.X then return x.X < y.X end

			if x.Z ~= y.Z then return x.Z < y.Z end

			return x.Y < y.Y

		end)



		local chosen = {}

		for _ = 1, NeonRng:NextInteger(2, 4) do

			if #sorted > 0 then

				table.insert(chosen, {

					sorted[NeonRng:NextInteger(1, #sorted)],

					NeonRng:NextInteger(0, 10) / 100

				})

			end

		end



		if #chosen > 0 then

			task.delay(chosen[1][2], FlickerRooms)

		end



		for _, item in ipairs(chosen) do

			local part, jitter = item[1], item[2]

			task.spawn(function()

				if Shutdown then

					return

				end



				if part and part.Parent then

					local oldColor = part.Color



					task.wait(jitter)



					if Shutdown then

						if part.Parent then

							part.Color = oldColor



							local lights = LightStandMap[part]



							if lights then

								for _, light in ipairs(lights) do

									if light.Parent then

										light.Color = LightOriginalColors[light] or oldColor

									end

								end

							end

						end

						return

					end



					part.Color = Color3.fromRGB(252,202,3)



					local lights = LightStandMap[part]



					if lights then

						for _, light in ipairs(lights) do

							if light.Parent then

								light.Color = Color3.fromRGB(202,172,3)

							end

						end

					end

					

					task.wait(1.3)



					if not Shutdown and part.Parent then

						part.Color = oldColor



						if lights then

							for _, light in ipairs(lights) do

								if light.Parent then

									light.Color = LightOriginalColors[light] or oldColor

								end

							end

						end

					end

				end

			end)

		end

	end

end)



local BaseWalkSpeed = 15



local function UpdateWalkSpeed(progress)

	if not WalkSpeedControl then

		return

	end



	local value = math.clamp(progress / 100, 0, 1)



	local speed



	if value <= 0.6 then

		speed = BaseWalkSpeed - (value / 0.6) * 4

	else

		speed = 12 - ((value - 0.6) / 0.4) * 5

	end



	local char = LocalPlayer.Character

	local humanoid = char and char:FindFirstChildOfClass("Humanoid")



	if humanoid then

		humanoid.WalkSpeed = speed

	end

end



local LastEffect, LastBar



RenderConnection = RunService.RenderStepped:Connect(function(dt)

	local char = LocalPlayer.Character

	local hrp = char and char:FindFirstChild("HumanoidRootPart")



	if not hrp then

		return

	end



local PreviousProgress = LastBarProgress

LastBarProgress = StormProgress



local BarIncreased = StormProgress > PreviousProgress + 0.001



if BarIncreased then

	BarStableTime = 0

	BarDecaying = false

elseif StormProgress > 0 and not BarDecaying then

	BarStableTime += dt



	if BarStableTime >= BarDecayDelay then

		BarDecaying = true

	end

end



if BarDecaying then

	StormProgress = math.max(

		0,

		StormProgress - (BarDecaySpeed * dt)

	)



	if StormProgress <= 0 then

		StormProgress = 0

		BarDecaying = false

		BarStableTime = 0

	end

end



local effectValue = math.clamp(StormProgress / 100, 0, 1)



if effectValue ~= LastEffect then

	LastEffect = effectValue

	UpdateEffect(effectValue)

end

UpdateWalkSpeed(StormProgress)



	if not BarDestroyed and StormProgress >= MaxBar then

		BarDestroyed = true

		Orbs.Stop() -- người chơi chết: cầu bay lên và tan



		if LimboBar then

			LimboBar:Destroy()

		end



		local character = game.Players.LocalPlayer.Character

			or game.Players.LocalPlayer.CharacterAdded:Wait()



		local humanoid = character:WaitForChild("Humanoid")



		humanoid:TakeDamage(10000000000000000)



		task.spawn(function()

			CustomGitSound(

				"https://github.com/lynguyen26031993-design/-u/raw/refs/heads/main/Oblivion_Death.mp3?raw=true",

				3,

				10000000,

				"klakx",

				"Jumpsjc",

				workspace,

				false,

				Enum.RollOffMode.Linear,

				10

			)

		end)



		local jump



		repeat

			jump = workspace:FindFirstChild("Jumpsjc")

			task.wait()

		until jump



		jump:Play()



		jump.Ended:Connect(function()

			jump:Destroy()

		end)



		firesignal(game.ReplicatedStorage.RemotesFolder.DeathHint.OnClientEvent, {

			"What was that? ",

			"Seems like a nature disaster has happened",

			"its name is Limbo, avoid from the light",

		}, "Blue")



		game.ReplicatedStorage.GameStats[

			"Player_" .. game.Players.LocalPlayer.Name

		].Total.DeathCause.Value = "Limbo"

	end



	if BarDestroyed then

		return

	end



	if StormProgress ~= LastBar then

		LastBar = StormProgress

		TweenBarPercent(StormProgress, 0.1)

		Update2027(StormProgress)

	end



end)



RoomConnection = rooms.ChildAdded:Connect(function(room)

	task.spawn(function()

		task.wait(0.5)



		if Shutdown or not room.Parent then

			return

		end



		ProcessRoom(room)

		ProcessLightStands(room)

	end)

end)
