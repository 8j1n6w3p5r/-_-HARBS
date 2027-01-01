local seekcheck = workspace:FindFirstChild("SeekMovingNewClone")
if seekcheck then return end

---====== Services ======---
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local LocalPlayer = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("RemotesFolder")

local coloring = true
local raycastLoop = nil
local Attack = {busy = false, readyAt = 0} -- cầu nối giữa phần sao và phần phát hiện di chuyển
local speed = getgenv().FasterTrouble and 71 or 57

---====== Âm thanh ======---

-- kiểm tra nội dung có phải mp3 thật không (header ID3 hoặc frame sync 0xFF)
local function isMp3(data)
	return type(data) == "string" and #data > 200
		and (data:sub(1, 3) == "ID3" or data:byte(1) == 0xFF)
end

local function GitAud(soundgit, filename)
	local file = filename .. ".mp3"

	if isfile(file) then
		local ok, data = pcall(readfile, file)
		if ok and isMp3(data) then
			return (getcustomasset or getsynasset)(file)
		end
	end

	local ok, data = pcall(game.HttpGet, game, soundgit)
	if ok and isMp3(data) then
		writefile(file, data)
		return (getcustomasset or getsynasset)(file)
	end

	warn("[GitAud] Không tải được âm thanh: " .. tostring(soundgit))
	return ""
end

local function CustomGitSound(soundlink, volume, distance, filename, soundName, parent, looped, mode, emitter)
	local sound = Instance.new("Sound")
	sound.SoundId = GitAud(soundlink, filename)
	sound.Volume = volume or 1
	sound.RollOffMaxDistance = distance or 100
	sound.RollOffMinDistance = 5
	if mode then sound.RollOffMode = mode end
	sound.EmitterSize = emitter or 100000
	sound.PlaybackSpeed = 1
	sound.Name = soundName or "bgtheme"
	sound.Looped = looped or false
	sound.Parent = parent or workspace
	return sound
end

local JumpscareId = GitAud(
	"https://github.com/cakmay227-svg/Arctic-Mode-Scripts/raw/refs/heads/main/XRecorder_Edited_20260804_03.mp3?raw=true",
	"cllsldkfxj")

---====== Load spawner ======---
local Spawner = loadstring(game:HttpGet("https://raw.githubusercontent.com/8j1n6w3p5r/HAKFKAKAKSJJDJDEJJWWKIJXHBS/refs/heads/main/ceaseblaen"))()

local deathSound
task.spawn(function()
	deathSound = CustomGitSound(
		"https://github.com/8j1n6w3p5r/vojdhdncckoksjdfjjc/raw/refs/heads/main/XRecorder_Edited_20260731_01.mp3",
		2, 10000000, "jcjsjjxjxjejjs", "cjsjxjcjdjsjjxjx", workspace, false, Enum.RollOffMode.Inverse, 10)
end)

local charge = CustomGitSound(
	"https://github.com/lynguyen26031993-design/-u/raw/refs/heads/main/XRecorder_20260809_02.mp3",
	5, 10000000, "hhcjjjjjjjdjdjhu", "CHARGE", workspace, false, Enum.RollOffMode.Inverse, 10)

---====== Create entity ======---

local entity = Spawner:Create({
	Entity = {
		Name = "CeaseBla",
		Asset = "https://github.com/lynguyen26031993-design/-u/raw/refs/heads/main/Place_131351567799504_Model_CeaseMovijxng_1789902160.txt",
		HeightOffset = 0
	},
	Lights = {
		Flicker = {Enabled = false, Duration = 3},
		Shatter = false,
		Repair = false
	},
	Earthquake = {Enabled = false},
	CameraShake = {
		Enabled = true,
		Range = 50,
		Values = {3, 2, 0.1, 1}
	},
	Movement = {Speed = speed, Delay = 2, Reversed = false},
	Rebounding = {Enabled = false, Type = "Ambush", Min = 3, Max = 3, Delay = 1},
	Damage = {Enabled = true, IgnoreHiding = true, Range = 6, Amount = 125},
	Crucifixion = {Enabled = false, Range = 40, Resist = false, Break = true},
	Death = {
		Type = "Guiding",
		Hints = {"Death", "Hints", "Go", "Here"},
		Cause = "Cease"
	}
})

---====== Hàm dùng chung ======---

local function playSound(id, parent, volume, pitch)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.PlaybackSpeed = pitch
	sound.RollOffMaxDistance = 120
	sound.RollOffMinDistance = 8
	sound.Parent = parent
	sound:Play()
	Debris:AddItem(sound, 4)
end

local function setDeathHint(hint)
	pcall(function()
		ReplicatedStorage.GameStats["Player_" .. LocalPlayer.Name].Total.DeathCause.Value = "Cease"
		firesignal(Remotes.DeathHint.OnClientEvent, "You died to who you call Cease", hint, "Blue")
	end)
end

local function findEntity()
	local waited = 0
	while not (entity.Model or workspace:FindFirstChild("CeaseBla")) and waited < 5 do
		waited = waited + task.wait()
	end
	local model = entity.Model or workspace:FindFirstChild("CeaseBla")
	if not model then return end
	local center = model:FindFirstChildWhichIsA("BasePart", true)
	if not center then return end
	return model, center
end

---====== Các ngôi sao ======---

local function startStars()
	local IMAGE = "rbxassetid://5639840603"
	local COUNT = 10
	local RADIUS = 10
	local ORBIT_SPEED = 40
	local FORM_TIME = 0.6
	local INTERVAL = 0.07
	local SPEED = 100
	local STAR_SIZE = 2
	local HIT_RADIUS = 3
	local DAMAGE = 3
	local KNOCKBACK = 5
	local MAX_FLIGHT = 6
	local FALL_LIFE = 3
	local WAVE_DELAY = 0.03
	local MAX_ACTIVE = 60

	local SEEK_DELAY = 0.4     -- khóa bao lâu trước khi sao lao tới
	local SEEK_SPEED = 35      -- studs/giây
	local SEEK_DAMAGE = 8      -- sát thương mỗi sao khi lao tới
	local SEEK_TIMEOUT = 3     -- khóa tối đa bao lâu

	local SND_SPAWN = "rbxassetid://109263442556482"
	local SND_LAUNCH = "rbxassetid://117570443671176"
	local SND_IMPACT = "rbxassetid://4953447383"
	local SND_HIT = "rbxassetid://138164002773706"

	local model, center = findEntity()
	if not model then return end

	local folder = Instance.new("Folder")
	folder.Name = "CeaseStars"
	folder.Parent = workspace

	local rng = Random.new()
	local stars = {}
	local wave = {}

	local function spawnWave(startAngle)
		table.clear(wave)
		playSound(SND_SPAWN, center, 0.8, 1.4)
		for i = 1, COUNT do
			local part = Instance.new("Part")
			part.Name = "Star" .. i
			part.Size = Vector3.new(0.2, 0.2, 0.2)
			part.Transparency = 1
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false

			local pointLight = Instance.new("PointLight")
			pointLight.Range = 8
			pointLight.Brightness = 1.3
			pointLight.Color = Color3.fromRGB(255, 255, 0)
			pointLight.Parent = part

			local angle = (i - 1) * (math.pi * 2 / COUNT)
			part.Position = center.Position + Vector3.new(math.cos(angle + startAngle), 0, math.sin(angle + startAngle)) * RADIUS

			local gui = Instance.new("BillboardGui")
			gui.Size = UDim2.fromScale(STAR_SIZE, STAR_SIZE)
			gui.LightInfluence = 0
			gui.Brightness = 2
			gui.Parent = part

			local image = Instance.new("ImageLabel")
			image.Size = UDim2.fromScale(1, 1)
			image.BackgroundTransparency = 1
			image.Image = IMAGE
			image.ImageColor3 = Color3.fromRGB(255, 240, 0)
			image.Parent = gui

			part.Parent = folder
			local star = {part = part, gui = gui, image = image, light = pointLight, angle = angle, state = "orbit", age = 0}
			wave[i] = star
			table.insert(stars, star)
		end
	end

	local function knockback(hrp, direction)
		local flat = Vector3.new(direction.X, 0, direction.Z)
		if flat.Magnitude < 0.01 then flat = -hrp.CFrame.LookVector end
		flat = flat.Unit

		local att = Instance.new("Attachment")
		att.Parent = hrp
		local lv = Instance.new("LinearVelocity")
		lv.Attachment0 = att
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.ForceLimitMode = Enum.ForceLimitMode.PerAxis
		lv.MaxAxesForce = Vector3.new(60000, 0, 60000)
		lv.VectorVelocity = flat * KNOCKBACK
		lv.Parent = att

		hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity + Vector3.new(0, 15, 0)
		TweenService:Create(lv, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{VectorVelocity = Vector3.zero}):Play()
		Debris:AddItem(att, 0.3)
	end

	local worldParams = RaycastParams.new()
	worldParams.FilterType = Enum.RaycastFilterType.Exclude
	worldParams.RespectCanCollide = true

	local playerParams = RaycastParams.new()
	playerParams.FilterType = Enum.RaycastFilterType.Include

	local function refreshFilters()
		local exclude = {folder, model}
		local body = {}
		local char = LocalPlayer.Character
		if char then
			table.insert(exclude, char)
			for _, p in ipairs(char:GetChildren()) do
				if p:IsA("BasePart") then table.insert(body, p) end
			end
		end
		worldParams.FilterDescendantsInstances = exclude
		playerParams.FilterDescendantsInstances = body
		return char, #body > 0
	end

	local function randomDirection()
		local a = rng:NextNumber(0, math.pi * 2)
		return Vector3.new(math.cos(a), rng:NextNumber(-0.5, 0.8), math.sin(a)).Unit
	end

	local function launch(star)
		local outward = Vector3.new(math.cos(star.angle), 0, math.sin(star.angle))
		local wall = workspace:Raycast(center.Position, outward * RADIUS, worldParams)
		if wall then
			star.part.Position = wall.Position - outward * HIT_RADIUS
		end

		star.state = "fly"
		playSound(SND_LAUNCH, star.part, 0.7, rng:NextNumber(1.2, 1.7))
		star.age = 0
		star.dir = (outward + Vector3.new(0, rng:NextNumber(0, 0.4), 0)).Unit
		star.target = star.dir
		star.nextTurn = rng:NextNumber(0.15, 0.35)
		star.turnRate = rng:NextNumber(3, 7)
		star.curve = rng:NextNumber(-2.5, 2.5)
		star.speed = SPEED + rng:NextNumber(-4, 4)

		TweenService:Create(star.gui, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{Size = UDim2.fromScale(STAR_SIZE * 2, STAR_SIZE * 2)}):Play()
	end

	local function startFall(star, velocity)
		star.state = "fall"
		star.age = 0
		star.velocity = velocity
		playSound(SND_IMPACT, star.part, 0.6, rng:NextNumber(1.3, 1.8))
	end

	local elapsed, orbitAngle, launched = 0, 0, 0
	local connection
	local lockedHRP, lockTimer = nil, 0
	spawnWave(0)

	local function release()
		if lockedHRP and lockedHRP.Parent then
			lockedHRP.Anchored = false
		end
		lockedHRP = nil
		Attack.busy = false
		Attack.readyAt = os.clock() + 2
	end

	Attack.start = function(hrp)
		if Attack.busy or os.clock() < Attack.readyAt or not connection then return end

		local ring = 0
		for _, s in ipairs(stars) do
			if s.state == "orbit" then ring = ring + 1 end
		end
		if ring == 0 then spawnWave(orbitAngle) end

		Attack.busy = true
		lockedHRP, lockTimer = hrp, 0
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.Anchored = true

		playSound(SND_LAUNCH, hrp, 1, 1.2)
		for _, s in ipairs(stars) do
			if s.state == "orbit" then
				s.state = "seek"
				TweenService:Create(s.gui, TweenInfo.new(SEEK_DELAY, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{Size = UDim2.fromScale(STAR_SIZE * 2, STAR_SIZE * 2)}):Play()
			end
		end
	end

	local function cleanup()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		release()
		Attack.start = nil
		folder:Destroy()
		table.clear(stars)
	end

	connection = RunService.Heartbeat:Connect(function(dt)
		if not model.Parent or not center.Parent or not folder.Parent then
			cleanup()
			return
		end

		dt = math.min(dt, 0.05)
		orbitAngle = orbitAngle + (ORBIT_SPEED / RADIUS) * dt
		local char, hasBody = refreshFilters()

		if Attack.busy then
			lockTimer = lockTimer + dt
		else
			elapsed = elapsed + dt
			while launched < COUNT and elapsed >= FORM_TIME + launched * INTERVAL do
				launched = launched + 1
				local s = wave[launched]
				s.angle = s.angle + orbitAngle
				launch(s)
			end

			local waveEnd = FORM_TIME + (COUNT - 1) * INTERVAL + WAVE_DELAY
			if launched >= COUNT and elapsed >= waveEnd and #stars + COUNT <= MAX_ACTIVE then
				spawnWave(orbitAngle)
				elapsed, launched = 0, 0
			end
		end

		for i = #stars, 1, -1 do
			local star = stars[i]
			local part = star.part

			if star.state == "orbit" then
				local a = star.angle + orbitAngle
				part.Position = center.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * RADIUS

			elseif star.state == "seek" then
				if not lockedHRP or not lockedHRP.Parent then
					startFall(star, Vector3.zero)
				elseif lockTimer >= SEEK_DELAY then
					local offset = lockedHRP.Position - part.Position
					local step = SEEK_SPEED * dt
					if offset.Magnitude <= step + 1 then
						part.Position = lockedHRP.Position
						local hum = lockedHRP.Parent:FindFirstChildOfClass("Humanoid")
						if hum and hum.Health > 0 then
							hum:TakeDamage(SEEK_DAMAGE)
							playSound(SND_HIT, SoundService, 0.8, 1)
							if hum.Health <= 0 then setDeathHint("Stand still when it is near") end
						end
						startFall(star, Vector3.new(rng:NextNumber(-8, 8), 10, rng:NextNumber(-8, 8)))
					else
						part.Position = part.Position + offset.Unit * step
					end
				end

			elseif star.state == "fly" then
				star.age = star.age + dt
				star.nextTurn = star.nextTurn - dt
				if star.nextTurn <= 0 then
					star.target = randomDirection()
					star.curve = rng:NextNumber(-2.5, 2.5)
					star.nextTurn = rng:NextNumber(0.2, 0.55)
				end

				star.target = CFrame.Angles(0, star.curve * dt, 0):VectorToWorldSpace(star.target)
				local blended = star.dir:Lerp(star.target, 1 - math.exp(-star.turnRate * dt))
				if blended.Magnitude > 0.05 then star.dir = blended.Unit end

				local step = star.dir * star.speed * dt
				local wall = workspace:Spherecast(part.Position, HIT_RADIUS, step, worldParams)
				local hit = hasBody and workspace:Spherecast(part.Position, HIT_RADIUS, step, playerParams)

				if hit and (not wall or hit.Distance <= wall.Distance) then
					local hum = char:FindFirstChildOfClass("Humanoid")
					local hrp = char:FindFirstChild("HumanoidRootPart")
					if hum and hrp and hum.Health > 0 then
						hum:TakeDamage(DAMAGE)
						if not hrp.Anchored then knockback(hrp, star.dir) end
						playSound(SND_HIT, SoundService, 0.8, 1)
						if hum.Health <= 0 then setDeathHint("Dodge the stars") end
					end
					part.Position = part.Position + star.dir * hit.Distance
					startFall(star, -star.dir * 6)
				elseif wall then
					part.Position = part.Position + star.dir * wall.Distance
					startFall(star, wall.Normal * 8)
				else
					part.Position = part.Position + step
					if star.age >= MAX_FLIGHT then
						startFall(star, star.dir * 8)
					end
				end

			else -- "fall"
				star.age = star.age + dt
				if not star.resting then
					star.velocity = star.velocity - Vector3.new(0, workspace.Gravity * dt, 0)
					local step = star.velocity * dt
					local ground = step.Magnitude > 0 and workspace:Spherecast(part.Position, HIT_RADIUS, step, worldParams)
					if ground then
						part.Position = part.Position + step.Unit * ground.Distance
						local n = ground.Normal
						local bounced = (star.velocity - 2 * star.velocity:Dot(n) * n) * 0.35
						if n.Y > 0.6 and bounced.Magnitude < 8 then
							star.resting = true
						else
							star.velocity = bounced
						end
					else
						part.Position = part.Position + step
					end
				end

				if star.age >= FALL_LIFE and not star.fading then
					star.fading = true
					TweenService:Create(star.image, TweenInfo.new(0.5), {ImageTransparency = 1}):Play()
					TweenService:Create(star.light, TweenInfo.new(0.5), {Brightness = 0}):Play()
				end
				if star.age >= FALL_LIFE + 0.5 then
					part:Destroy()
					table.remove(stars, i)
				end
			end
		end

		if Attack.busy then
			local pending = false
			for _, s in ipairs(stars) do
				if s.state == "seek" then pending = true break end
			end
			if not pending or lockTimer >= SEEK_TIMEOUT then
				for _, s in ipairs(stars) do
					if s.state == "seek" then startFall(s, Vector3.zero) end
				end
				release()
				spawnWave(orbitAngle)
				elapsed, launched = 0, 0
			end
		end
	end)
end

---====== Trail ======---

local function startTrail()
	local HEIGHT = 7
	local LIFETIME = 6
	local TOUCH_WIDTH = 1.5
	local DAMAGE = 2
	local TICK = 0.1
	local SND_HUM = "rbxasset://sounds/action_falling.mp3"
	local SND_BURN = "rbxasset://sounds/electronicpingshort.wav"

	local model, center = findEntity()
	if not model then return end

	local holder = Instance.new("Part")
	holder.Name = "CeaseTrailHolder"
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.CFrame = CFrame.new(center.Position)
	holder.Parent = workspace

	local humSound = Instance.new("Sound")
	humSound.Name = "TrailHum"
	humSound.SoundId = SND_HUM
	humSound.Looped = true
	humSound.Volume = 0.8
	humSound.PlaybackSpeed = 0.6
	humSound.RollOffMaxDistance = 150
	humSound.RollOffMinDistance = 10
	humSound.Parent = holder
	humSound:Play()

	local function makeTrail(height, colors, startAlpha)
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, height / 2, 0)
		a0.Parent = holder
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -height / 2, 0)
		a1.Parent = holder

		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Color = colors
		trail.Lifetime = LIFETIME
		trail.MinLength = 0.1
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Brightness = 3
		trail.FaceCamera = false
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, startAlpha),
			NumberSequenceKeypoint.new(0.6, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.WidthScale = NumberSequence.new(1, 0.5)
		trail.Parent = holder
		return trail
	end

	local outer = makeTrail(HEIGHT, ColorSequence.new(
		Color3.fromRGB(255, 230, 40), Color3.fromRGB(255, 150, 0)), 0.2)
	local core = makeTrail(HEIGHT * 0.4, ColorSequence.new(
		Color3.fromRGB(255, 255, 220), Color3.fromRGB(255, 220, 30)), 0)

	local points = {{pos = center.Position, time = os.clock()}}
	local fading = false
	local cooldown, burnCooldown = 0, 0
	local connection

	local function isTouching(position)
		for i = 2, #points do
			local a, b = points[i - 1].pos, points[i].pos
			if not points[i].broken then
				local ab = b - a
				local flat = Vector3.new(ab.X, 0, ab.Z)
				local ap = position - a
				local t = 0
				if flat.Magnitude > 0.001 then
					t = math.clamp(Vector3.new(ap.X, 0, ap.Z):Dot(flat) / flat:Dot(flat), 0, 1)
				end
				local diff = position - (a + ab * t)
				if Vector3.new(diff.X, 0, diff.Z).Magnitude <= TOUCH_WIDTH
					and math.abs(diff.Y) <= HEIGHT / 2 + 2.5 then
					return true
				end
			end
		end
		return false
	end

	connection = RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local alive = model.Parent and center.Parent

		if alive then
			local pos = center.Position
			holder.CFrame = CFrame.new(pos)
			local last = points[#points]
			local distance = last and (pos - last.pos).Magnitude or math.huge
			if distance > 0.5 then
				local teleported = distance > 30
				if teleported then
					outer:Clear()
					core:Clear()
				end
				table.insert(points, {pos = pos, time = now, broken = teleported})
			end
		end

		if not alive and not fading then
			fading = true
			TweenService:Create(humSound, TweenInfo.new(LIFETIME * 0.9), {Volume = 0}):Play()
		end

		while points[1] and now - points[1].time > LIFETIME * 0.9 do
			table.remove(points, 1)
		end

		if not alive and #points < 2 then
			connection:Disconnect()
			task.delay(LIFETIME * 0.1, function() holder:Destroy() end)
			return
		end

		cooldown = math.max(cooldown - dt, 0)
		burnCooldown = math.max(burnCooldown - dt, 0)
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 and cooldown <= 0 and isTouching(hrp.Position) then
			cooldown = TICK
			hum:TakeDamage(DAMAGE)
			if burnCooldown <= 0 then
				burnCooldown = 0.3
				playSound(SND_BURN, SoundService, 0.5, 0.5)
			end
			if hum.Health <= 0 then setDeathHint("Don't touch the trail it leaves behind") end
		end
	end)
end

---====== Đổi màu đèn ======---

local Color = Color3.fromRGB(133, 149, 255)
local FlashColor = Color3.fromRGB(43, 128, 255)
local TWEEN_INFO = TweenInfo.new(2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

local function startLights()
	local CurrentRooms = workspace:WaitForChild("CurrentRooms")
	local connections = {}

	local function isLight(v)
		return v:IsA("PointLight") or v:IsA("SpotLight") or v:IsA("SurfaceLight")
			or (v:IsA("BasePart") and v.Material == Enum.Material.Neon)
	end

	local function isTarget(model)
		return model:IsA("Model") and (model.Name == "LightStand" or model.Name == "Chandelier")
	end

	local function setup(model)
		if not isTarget(model) or connections[model] then return end
		connections[model] = model.DescendantAdded:Connect(function(descendant)
			task.defer(function()
				if isLight(descendant) then descendant.Color = Color end
			end)
		end)
		-- chớp xanh rồi chuyển dần sang màu tím xanh
		for _, v in ipairs(model:GetDescendants()) do
			if isLight(v) then
				v.Color = FlashColor
				task.delay(1.5, function()
					if v.Parent then
						TweenService:Create(v, TWEEN_INFO, {Color = Color}):Play()
					end
				end)
			end
		end
	end

	for _, v in ipairs(CurrentRooms:GetDescendants()) do
		setup(v)
	end

	CurrentRooms.DescendantAdded:Connect(function(obj)
		if not coloring then return end
		task.defer(setup, obj)
	end)
end

---====== Phát hiện di chuyển ======---

local function startDetector()
	local model = findEntity()
	if not model then return end

	local char = LocalPlayer.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if getgenv().CeaseDiedConn then getgenv().CeaseDiedConn:Disconnect() end
	if humanoid then
		getgenv().CeaseDiedConn = humanoid.Died:Connect(function()
			if deathSound then SoundService:PlayLocalSound(deathSound) end
		end)
	end

	local hitboxRange = 60
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {model}

	raycastLoop = RunService.Heartbeat:Connect(function()
		if not model.Parent or Attack.busy or not Attack.start then return end

		local chr = LocalPlayer.Character
		local hrp = chr and chr:FindFirstChild("HumanoidRootPart")
		local hum = chr and chr:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then return end

		local origin = model:GetPivot().Position
		local direction = (hrp.Position - origin).Unit
		local result = workspace:Raycast(origin, direction * hitboxRange, params)

		if result and result.Instance:IsDescendantOf(chr)
			and hum.MoveDirection.Magnitude > 0.1
			and hrp.AssemblyLinearVelocity.Magnitude > 2 then
			Attack.start(hrp)
		end
	end)
end

---====== Callbacks ======---

entity:SetCallback("OnSpawned", function()
	print("Entity has spawned")
	getgenv().CeaseStop = true

	task.spawn(startStars)
	task.spawn(startTrail)
	task.spawn(startLights)
	task.spawn(startDetector)

	local CameraShaker = require(ReplicatedStorage.CameraShaker)
	local camera = workspace.CurrentCamera
	local shaker = CameraShaker.new(Enum.RenderPriority.Camera.Value, function(cf)
		camera.CFrame = camera.CFrame * cf
	end)
	shaker:Start()
	shaker:Shake(CameraShaker.Presets.Earthquake)

	playSound("rbxassetid://9125632539", workspace, 2, 0.5)
	playSound("rbxassetid://166047422", workspace, 2, 1)
end)

entity:SetCallback("OnStartMoving", function()
	print("Entity has started moving")
end)

entity:SetCallback("OnCharging", function()
	charge:Play()
end)

entity:SetCallback("OnDespawning", function()
	print("Entity is despawning")
	getgenv().CeaseStop = false
	coloring = false

	if raycastLoop then
		raycastLoop:Disconnect()
		raycastLoop = nil
	end

	if getgenv().Desist then
		task.delay(4, function()
			loadstring(game:HttpGet("https://raw.githubusercontent.com/8j1n6w3p5r/HAKFKAKAKSJJDJDEJJWWKIJXHBS/refs/heads/main/Desist"))()
		end)
	end
end)

entity:SetCallback("OnChecking", function()
	local model = entity.Model or workspace:FindFirstChild("CeaseBla")

	local sound = Instance.new("Sound")
	sound.Name = "bbjjjjj"
	sound.SoundId = JumpscareId
	sound.Volume = 3
	sound.RollOffMaxDistance = 300
	sound.Parent = (model and model:FindFirstChild("HSUR", true)) or workspace
	sound:Play()

	local CameraShaker = require(ReplicatedStorage:WaitForChild("CameraShaker"))
	local camera = workspace.CurrentCamera
	local shaker = CameraShaker.new(Enum.RenderPriority.Camera.Value, function(cf)
		camera.CFrame = camera.CFrame * cf
	end)
	shaker:Start()
	shaker:ShakeOnce(5, 12, 0.05, 0.7, 0, 0.8)

	if model then
		for _, v in ipairs(model:GetDescendants()) do
			if v:IsA("PointLight") then
				local range = v.Range
				TweenService:Create(v, TWEEN_INFO, {Range = range * 3}):Play()
				task.delay(4, function()
					if v.Parent then
						TweenService:Create(v, TweenInfo.new(1), {Range = range}):Play()
					end
				end)
			end
		end
	end

	task.wait(3)
	entity:Resume()
end)

entity:SetCallback("OnDespawned", function()
	print("Entity has despawned")
end)

entity:SetCallback("OnDamagePlayer", function(newHealth)
	if newHealth <= 0 then
		setDeathHint("Cease is capable of hearing you for miles so I recommend you to run away")
	end
end)

---====== Run entity ======---

entity:Run(true)
