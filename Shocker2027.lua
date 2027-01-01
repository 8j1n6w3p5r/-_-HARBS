local seekcheck = workspace:FindFirstChild("SeekMovingNewClone") 
if seekcheck then return end
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local RealTweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer -- [FW] phải khai báo trước phần pháo hoa

------------------------------------------------------------------
-- CEASE SYSTEM
-- getgenv().CeaseStop = true  -> đóng băng toàn bộ
-- getgenv().CeaseStop = false / nil -> chạy lại
------------------------------------------------------------------
local AllTweens = setmetatable({}, {__mode = "k"}) -- [tween] = props
local PausedTweens = {}
local Tracked = setmetatable({}, {__mode = "k"})
local Saved = { Sound = {}, Particle = {}, Track = {} }
local CeaseActive = false
local CeaseToken = 0
local FireworksAlive = 0 -- [FW][HAT] số hiệu ứng còn sống, giữ watcher chạy

-- Proxy: mọi TweenService:Create của script đều được ghi nhận để pause được
local TweenService = setmetatable({}, {
	__index = function(_, key)
		if key == "Create" then
			return function(_, inst, info, props)
				local tw = RealTweenService:Create(inst, info, props)
				AllTweens[tw] = props
				return tw
			end
		end
		local v = RealTweenService[key]
		if typeof(v) == "function" then
			return function(_, ...)
				return v(RealTweenService, ...)
			end
		end
		return v
	end
})

local function TrackInstance(inst)
	if inst then Tracked[inst] = true end
	return inst
end

-- Các hàm wait "biết đóng băng" (thời gian lúc freeze KHÔNG bị tính)
local function CHeartbeat()
	local dt = RunService.Heartbeat:Wait()
	if CeaseActive then
		repeat RunService.Heartbeat:Wait() until not CeaseActive
		return 1 / 60
	end
	return dt
end

local function CRender()
	local dt = RunService.RenderStepped:Wait()
	if CeaseActive then
		repeat RunService.Heartbeat:Wait() until not CeaseActive
		return 1 / 60
	end
	return dt
end

local function CWait(t)
	if not t or t <= 0 then
		CHeartbeat()
		return true
	end
	local elapsed = 0
	while elapsed < t do
		elapsed += CHeartbeat()
	end
	return true
end

-- Thay cho Debris:AddItem (Debris vẫn đếm giờ khi freeze)
local function CDebris(inst, t)
	task.spawn(function()
		CWait(t)
		if inst and inst.Parent then
			inst:Destroy()
		end
	end)
end

local FREEZE_INFO = TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local RESUME_INFO = TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local function TweenNumber(from, to, info, callback)
	local v = Instance.new("NumberValue")
	v.Value = from
	v.Changed:Connect(callback)
	local tw = RealTweenService:Create(v, info, {Value = to})
	tw.Completed:Connect(function()
		v:Destroy()
	end)
	tw:Play()
end

local function CollectTargets()
	local sounds, particles, tracks = {}, {}, {}

	local function scan(i)
		if i:IsA("Sound") then
			sounds[i] = true
		elseif i:IsA("ParticleEmitter") then
			particles[i] = true
		elseif i:IsA("Animator") then
			for _, tr in next, i:GetPlayingAnimationTracks() do
				tracks[tr] = true
			end
		end
	end

	for root in next, Tracked do
		scan(root)
		for _, d in next, root:GetDescendants() do
			scan(d)
		end
	end

	return sounds, particles, tracks
end

local function ApplyCease()
	CeaseActive = true
	CeaseToken += 1

	-- 1) Pause mọi tween của script
	for tw in next, AllTweens do
		if tw.PlaybackState == Enum.PlaybackState.Playing then
			tw:Pause()
			PausedTweens[tw] = true
		end
	end

	-- 2) Sound -> PlaybackSpeed 0, Particle -> TimeScale 0, Animation -> Speed 0 (0.5s)
	local sounds, particles, tracks = CollectTargets()

	for s in next, sounds do
		if Saved.Sound[s] == nil then Saved.Sound[s] = s.PlaybackSpeed end
		RealTweenService:Create(s, FREEZE_INFO, {PlaybackSpeed = 0}):Play()
	end

	for p in next, particles do
		if Saved.Particle[p] == nil then Saved.Particle[p] = p.TimeScale end
		RealTweenService:Create(p, FREEZE_INFO, {TimeScale = 0}):Play()
	end

	for tr in next, tracks do
		if Saved.Track[tr] == nil then Saved.Track[tr] = tr.Speed end
		TweenNumber(tr.Speed, 0, FREEZE_INFO, function(val)
			pcall(tr.AdjustSpeed, tr, val)
		end)
	end
end

local function ReleaseCease()
	CeaseToken += 1
	local token = CeaseToken

	-- 1) Bật lại loop
	CeaseActive = false

	-- 2) Resume tween đã pause.
	--    Tween có PlaybackSpeed sẽ resume SAU khi sound hồi xong (0.8s) để không giành quyền với tween hồi phục.
	for tw in next, PausedTweens do
		local props = AllTweens[tw]
		if props and props.PlaybackSpeed ~= nil then
			task.delay(0.8, function()
				if token == CeaseToken and not CeaseActive and PausedTweens[tw] then
					PausedTweens[tw] = nil
					pcall(tw.Play, tw)
				end
			end)
		else
			PausedTweens[tw] = nil
			pcall(tw.Play, tw)
		end
	end

	-- 3) Tween mọi thứ về giá trị gốc (0.8s)
	for s, orig in next, Saved.Sound do
		pcall(function()
			RealTweenService:Create(s, RESUME_INFO, {PlaybackSpeed = orig}):Play()
		end)
	end
	for p, orig in next, Saved.Particle do
		pcall(function()
			RealTweenService:Create(p, RESUME_INFO, {TimeScale = orig}):Play()
		end)
	end
	for tr, orig in next, Saved.Track do
		TweenNumber(tr.Speed, orig, RESUME_INFO, function(val)
			pcall(tr.AdjustSpeed, tr, val)
		end)
	end

	-- 4) Dọn bảng lưu (bỏ qua nếu giữa chừng bị freeze lại)
	task.delay(0.9, function()
		if token == CeaseToken and not CeaseActive then
			Saved.Sound, Saved.Particle, Saved.Track = {}, {}, {}
		end
	end)
end

local CeaseWatcherRunning = false

-- Kiểm tra getgenv().CeaseStop liên tục từ lúc entity spawn đến khi biến mất
local function StartCeaseWatcher(model)
	if CeaseWatcherRunning then return end
	CeaseWatcherRunning = true

	task.spawn(function()
		while (model and model.Parent) or FireworksAlive > 0 do -- [FW]
			local want = getgenv().CeaseStop == true
			if want and not CeaseActive then
				ApplyCease()
			elseif not want and CeaseActive then
				ReleaseCease()
			end
			RunService.Heartbeat:Wait() -- watcher dùng wait thật
		end

		if CeaseActive then
			ReleaseCease()
		end
		CeaseWatcherRunning = false
	end)
end

------------------------------------------------------------------
-- [FW] FIREWORK ATTACK SYSTEM
------------------------------------------------------------------
local FW_IMAGE = "rbxassetid://70643183936196"
local FW_BOOM = "rbxassetid://92353219346615" -- đổi ID nếu muốn tiếng khác
local FW_FIRE = "rbxasset://textures/particles/fire_main.dds"
local FW_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
-- [FW-SFX] âm thanh pháo hoa, đổi ID nếu muốn tiếng khác (giống FW_BOOM)
local FW_LAUNCH = "rbxassetid://128139595268642" -- vút lên khi quả pháo xuất hiện
local FW_FLY = "rbxassetid://80814882829259" -- tiếng rít lặp khi pháo bay quanh người chơi
local FW_CRACKLE = "rbxassetid://134947109312227" -- tiếng lách tách (pop ngẫu nhiên khi bay, đuôi nổ)
local FW_CHIME = "rbxassetid://6111738677" -- tiếng "ting" khi chữ 2027 hiện ra
local FireworkSystems = setmetatable({}, {__mode = "k"}) -- [model] = controller

local function clampLength(v, max)
	return v.Magnitude > max and v.Unit * max or v
end

local function fxPart(folder, position)
	local p = Instance.new("Part")
	p.Size = Vector3.one * 0.2
	p.Position = position
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Transparency = 1
	p.Parent = folder
	return p
end

local function makeEmitter(parent, texture, c1, c2, size, life, rate, speed)
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(c1, c2)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(life * 0.6, life)
	e.Speed = NumberRange.new(speed * 0.3, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Rate = rate
	e.Parent = parent
	return e
end

local function makeBillboard(part, w, h)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(w, h)
	gui.LightInfluence = 0
	gui.MaxDistance = 250
	gui.Parent = part
	return gui
end

-- [FW-SFX] tạo Sound gắn vào part: là âm 3D, phát từ vị trí quả pháo
local function fxSound(parent, id, volume, speed, looped)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.Looped = looped
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = 150
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.Parent = parent
	return s
end

local function CreateFireworks(model, character)
	local rng = Random.new()
	local base = model:WaitForChild("Base")

	local folder = Instance.new("Folder")
	folder.Name = "ShockerFireworks"
	folder.Parent = workspace
	TrackInstance(folder)
	FireworksAlive += 1

	local phase = "follow" -- follow -> orbit -> strike
	local speedNow = 10
	local syncSound
	local burst = 0
	local clock, phaseTime, strikeTime = 0, 0, 0
	local orbitClock
	local center = base.Position
	local list, effects = {}, {}

	local startAngle = rng:NextNumber(0, math.pi * 2)
	for i = 1, 3 do
		local part = fxPart(folder, base.Position)
		part.Name = "Firework" .. i

		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.Image = FW_IMAGE
		image.ScaleType = Enum.ScaleType.Fit
		image.Parent = makeBillboard(part, 2.6, 2.6)

		local emitters = {
			makeEmitter(part, FW_FIRE, Color3.fromRGB(255, 235, 120), Color3.fromRGB(255, 70, 20), 1, 0.4, 45, 1),
			makeEmitter(part, FW_SPARK, Color3.fromRGB(255, 255, 220), Color3.fromRGB(255, 180, 40), 0.35, 0.8, 14, 5),
		}
		emitters[2].Acceleration = Vector3.new(0, -6, 0)

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 170, 60)
		light.Range = 8
		light.Brightness = 2
		light.Parent = part

		-- [FW-SFX] âm thanh của từng quả: vút lên, rít khi bay, lách tách ngẫu nhiên
		fxSound(part, FW_LAUNCH, 0.6, rng:NextNumber(0.9, 1.1), false):Play()
		local whistle = fxSound(part, FW_FLY, 0.35, rng:NextNumber(0.9, 1.1), true)
		whistle:Play()
		local crackle = fxSound(part, FW_CRACKLE, 0.3, rng:NextNumber(1.4, 2), false)

		list[i] = {
			part = part, image = image, emitters = emitters, light = light,
			whistle = whistle, crackle = crackle, popTimer = rng:NextNumber(0.2, 0.6),
			offset = Vector3.zero,
			angle = startAngle + (i - 1) * 2.1 + rng:NextNumber(-0.5, 0.5),
			turn = rng:NextNumber(0.7, 1.6) * (i == 2 and -1 or 1),
			radius = rng:NextNumber(5.5, 7.5),
			height = rng:NextNumber(-1, 3),
			orbitRadius = rng:NextNumber(9, 12),
			seed = rng:NextNumber(0, 100),
			rotation = 0,
			state = "fly", -- fly | strike | done
		}
	end

	local function livingRoot()
		local char = LocalPlayer.Character
		if char ~= character or not char.Parent then return nil end
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then return nil end
		return char:FindFirstChild("HumanoidRootPart"), humanoid
	end

	local function addEffect(duration, update, cleanup)
		table.insert(effects, { age = 0, duration = duration, update = update, cleanup = cleanup })
	end

	local function extinguish(f)
		if f.state == "done" then return end
		f.state = "done"
		f.image.Visible = false
		f.light.Enabled = false
		for _, e in f.emitters do e.Enabled = false end
		-- [FW-SFX] tắt tiếng rít dần trước khi part bị xoá
		TweenService:Create(f.whistle, TweenInfo.new(0.4), { Volume = 0 }):Play()
		local part = f.part
		addEffect(1, nil, function() part:Destroy() end)
	end

	local function extinguishAll()
		for _, f in list do extinguish(f) end
	end

	-- humanoid = nil nghĩa là nổ vào tường/vật thể: có hiệu ứng, không sát thương
	local function explode(f, position, humanoid)
		if f.state == "done" then return end
		extinguish(f)
		if humanoid then
			humanoid:TakeDamage(5)
		end

		local explosion = Instance.new("Explosion")
		explosion.BlastPressure = 0
		explosion.BlastRadius = 0
		explosion.DestroyJointRadiusPercent = 0
		explosion.ExplosionType = Enum.ExplosionType.NoCraters
		explosion.Visible = false -- hình ảnh nổ dùng particle để đóng băng được
		explosion.Position = position
		explosion.Parent = folder

		local boom = fxPart(folder, position)
		local sound = Instance.new("Sound")
		sound.SoundId = FW_BOOM
		sound.Volume = 1.5
		sound.PlaybackSpeed = rng:NextNumber(0.9, 1.15)
		sound.Parent = boom
		sound:Play()

		-- [FW-SFX] lớp lách tách đi kèm tiếng nổ
		fxSound(boom, FW_CRACKLE, 1.2, rng:NextNumber(0.8, 1.0), false):Play()

		local sparks = makeEmitter(boom, FW_SPARK, Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 60, 160), 0.8, 1.1, 0, 22)
		sparks.Drag = 3
		sparks.Acceleration = Vector3.new(0, -10, 0)
		sparks:Emit(45)
		makeEmitter(boom, FW_FIRE, Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 60, 20), 3, 0.5, 0, 8):Emit(18)

		local flash = Instance.new("PointLight")
		flash.Color = Color3.fromRGB(255, 200, 80)
		flash.Range = 18
		flash.Brightness = 5
		flash.Parent = boom

		addEffect(2.5, function(age)
			flash.Brightness = 5 * math.max(1 - age / 0.6, 0)
		end, function()
			boom:Destroy()
		end)

		if not humanoid then return end

		local textPart = fxPart(folder, position)
		local gui = makeBillboard(textPart, 1, 0.5)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.GothamBlack
		label.Text = "2027"
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(255, 210, 40)
		label.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(255, 130, 0)
		stroke.Thickness = 2
		stroke.Parent = label

		-- [FW-SFX] tiếng "ting" khi chữ 2027 hiện ra
		fxSound(textPart, FW_CHIME, 0.9, 1, false):Play()

		addEffect(2, function(age)
			local pop = math.min(age / 0.25, 1)
			local scale = 2 + 2.5 * (1 - (1 - pop) ^ 3)
			gui.Size = UDim2.fromScale(scale, scale * 0.45)
			gui.StudsOffsetWorldSpace = Vector3.new(0, 4 * (1 - (1 - math.min(age / 1.8, 1)) ^ 2), 0)
			local fade = math.clamp((age - 0.9) / 0.9, 0, 1)
			label.TextTransparency = fade
			stroke.Transparency = 0.25 + 0.75 * fade
		end, function()
			textPart:Destroy()
		end)
	end

	-- tìm vật cản trên đoạn bay, bỏ qua part vô hình
	local function findObstacle(from, move)
		local exclude = { folder, character, model }
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.RespectCanCollide = true
		for _ = 1, 6 do
			params.FilterDescendantsInstances = exclude
			local hit = workspace:Raycast(from, move, params)
			if not hit then return nil end
			if hit.Instance:IsA("Terrain") or hit.Instance.Transparency < 0.95 then
				return hit
			end
			table.insert(exclude, hit.Instance)
		end
		return nil
	end

	local function place(f, position, dt)
		local velocity = (position - f.part.Position) / math.max(dt, 1 / 240)
		f.part.Position = position

		local camera = workspace.CurrentCamera
		if camera and velocity.Magnitude > 0.5 then
			local v = camera.CFrame:VectorToObjectSpace(velocity)
			local wanted = math.deg(math.atan2(v.X, v.Y))
			local diff = (wanted - f.rotation + 180) % 360 - 180
			f.rotation += diff * (1 - math.exp(-14 * dt))
			f.image.Rotation = f.rotation
		end
		f.light.Brightness = 2 + math.noise(clock * 8, f.seed) * 1.2
	end

	-- rời entity, bay tới quanh người chơi
	local function startOrbit()
		if phase ~= "follow" then return end
		phase, phaseTime, orbitClock = "orbit", 0, nil
		speedNow, burst = 20, 1

		local sum = Vector3.zero
		for _, f in list do sum += f.part.Position end
		center = sum / #list

		local root = livingRoot()
		local around = root and root.Position or center
		for _, f in list do
			local rel = f.part.Position - around
			f.angle = math.atan2(rel.Z, rel.X) + rng:NextNumber(-0.6, 0.6)
		end
	end

	local function update(dt)
		clock += dt
		phaseTime += dt
		burst *= math.exp(-2.2 * dt)

		-- [FW-SFX] lách tách ngẫu nhiên khi pháo đang bay hoặc lao tới
		for _, f in list do
			if f.state ~= "done" then
				f.popTimer -= dt
				if f.popTimer <= 0 then
					f.popTimer = rng:NextNumber(0.25, 0.7)
					f.crackle:Stop()
					f.crackle:Play()
				end
			end
		end

		if phase == "follow" then
			-- đồng bộ tốc độ 10 -> 20 theo đúng PlaybackSpeed của playSound
			if syncSound and syncSound.Parent then
				local alpha = math.clamp((syncSound.PlaybackSpeed - 0.7) / 1.3, 0, 1)
				speedNow = math.max(speedNow, 10 + 10 * alpha)
			end

			if not model.Parent or not base.Parent then
				extinguishAll() -- entity bị huỷ trước khi lao tới (hiding, crucifix...)
				return
			end

			for _, f in list do
				if f.state == "fly" then
					f.angle += f.turn * (speedNow / 14) * (1 + math.noise(clock * 0.9, f.seed)) * dt
					local radius = math.clamp(f.radius + math.noise(clock * 0.7, f.seed + 7) * 2, 5, 8)
					local goal = Vector3.new(
						math.cos(f.angle) * radius,
						f.height + math.sin(clock * 2.1 + f.seed) * 1.2,
						math.sin(f.angle) * radius
					)
					f.offset += clampLength(goal - f.offset, speedNow * dt)
					place(f, base.Position + f.offset, dt)
				end
			end
			return
		end

		local root, humanoid = livingRoot()
		if not root then
			extinguishAll()
			return
		end

		center = center:Lerp(root.Position, 1 - math.exp(-5 * dt))

		for i, f in list do
			if f.state == "fly" and phase == "strike" and strikeTime >= (i - 1) * 0.5 then
				-- khoá hướng tại thời điểm bắt đầu, không bám theo
				f.state = "strike"
				local diff = root.Position - f.part.Position
				f.direction = diff.Magnitude > 0.01 and diff.Unit or Vector3.zAxis
				f.range = diff.Magnitude + 18
				f.travelled = 0
			end

			if f.state == "fly" then
				f.angle += f.turn * (1.4 + math.noise(clock, f.seed) * 0.7) * dt
				local radius = f.orbitRadius + math.noise(clock * 0.8, f.seed + 3) * 2 + burst * 4
				local goal = center + Vector3.new(
					math.cos(f.angle) * radius,
					2.5 + math.sin(clock * 3 + f.seed) * 1.5,
					math.sin(f.angle) * radius
				)
				local delta = goal - f.part.Position
				if delta.Magnitude > 0.001 then
					local step = math.min(delta.Magnitude * (1 - math.exp(-7 * dt)), 55 * dt)
					place(f, f.part.Position + delta.Unit * step, dt)
				end

			elseif f.state == "strike" then
				local from = f.part.Position
				local move = f.direction * 18 * dt
				local k = math.clamp((root.Position - from):Dot(move) / math.max(move:Dot(move), 1e-6), 0, 1)
				local closest = from + move * k
				local hitsPlayer = (root.Position - closest).Magnitude <= 1.8
				local wall = findObstacle(from, move)

				if wall and (not hitsPlayer or wall.Distance < (closest - from).Magnitude) then
					explode(f, wall.Position + wall.Normal * 0.3, nil)
				elseif hitsPlayer then
					explode(f, closest, humanoid)
				else
					f.travelled += move.Magnitude
					place(f, from + move, dt)
					if f.travelled >= f.range then extinguish(f) end -- trượt
				end
			end
		end
	end

	local controller = {}

	function controller.sync(sound)
		syncSound = sound
	end

	controller.attack = startOrbit -- Shocker lao tới: pháo rời đi ngay
	controller.finale = startOrbit -- dự phòng nếu attack chưa được gọi

	task.spawn(function()
		local ok, err = pcall(function()
			while folder.Parent do
				local dt = math.min(CHeartbeat(), 0.1)

				-- tới quỹ đạo (tối đa 2s), xoay đủ 1.5s rồi tấn công
				if phase == "orbit" then
					if not orbitClock then
						local root = livingRoot()
						local near = root ~= nil
						for _, f in list do
							if near and f.state == "fly" and (f.part.Position - root.Position).Magnitude > 15 then
								near = false
							end
						end
						if near or phaseTime > 2 then orbitClock = 0 end
					else
						orbitClock += dt
						if orbitClock >= 1.5 then
							phase, strikeTime = "strike", 0
						end
					end
				elseif phase == "strike" then
					strikeTime += dt
				end

				update(dt)

				for i = #effects, 1, -1 do
					local e = effects[i]
					e.age += dt
					if e.update then e.update(e.age) end
					if e.age >= e.duration then
						e.cleanup()
						table.remove(effects, i)
					end
				end

				local done = #effects == 0
				for _, f in list do
					if f.state ~= "done" then done = false end
				end
				if done then break end
			end
		end)
		if not ok then warn("[Firework]", err) end

		folder:Destroy()
		FireworksAlive -= 1
		FireworkSystems[model] = nil
	end)

	return controller
end

------------------------------------------------------------------
-- [HAT] MŨ LƯỠI TRAI 2027
------------------------------------------------------------------
local HAT_IMAGE = "rbxassetid://117887273812183"
local HAT_SCREEN_SCALE = 0.18 -- cỡ mũ so với chiều cao màn hình
local HAT_TILT = 20           -- độ nghiêng về bên phải của entity
local HAT_LIFT = 0.25         -- đẩy ảnh lên trên đỉnh đầu
local HatSystems = setmetatable({}, {__mode = "k"})

local function CreateHat(model, character)
	local head = model:FindFirstChildWhichIsA("BasePart", true)
	if not head then return nil end

	local folder = Instance.new("Folder")
	folder.Name = "ShockerHat"
	folder.Parent = workspace

	local carrier = fxPart(folder, head.Position)
	carrier.Name = "HatCarrier"

	local gui = Instance.new("BillboardGui")
	gui.LightInfluence = 0
	gui.SizeOffset = Vector2.new(0, HAT_LIFT)
	gui.MaxDistance = 300
	gui.Parent = carrier

	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.ScaleType = Enum.ScaleType.Fit
	image.Image = HAT_IMAGE
	image.Parent = gui

	-- hướng của entity tính tương đối theo head, để part xoay kiểu gì mũ vẫn đúng
	local reference = head.CFrame:ToObjectSpace(model:GetPivot()).Rotation
	local orientation = head.CFrame.Rotation * reference
	local rotation
	local detached = false

	local function updateSize(camera)
		local size = math.floor(camera.ViewportSize.Y * HAT_SCREEN_SCALE)
		if gui.Size.X.Offset ~= size then
			gui.Size = UDim2.fromOffset(size, size)
		end
	end

	local function follow()
		local camera = workspace.CurrentCamera
		updateSize(camera)
		orientation = head.CFrame.Rotation * reference

		local cf, s = head.CFrame, head.Size
		local halfY = (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2
		carrier.Position = head.Position + Vector3.new(0, halfY, 0)
		-- kéo về phía camera để thân entity không che mất mũ
		gui.StudsOffset = Vector3.new(0, 0, math.max(s.X, s.Y, s.Z) / 2 + 0.5)

		local up = camera.CFrame:VectorToObjectSpace(orientation.UpVector)
		local roll = math.deg(math.atan2(up.X, up.Y))
		rotation = roll + HAT_TILT * camera.CFrame.RightVector:Dot(orientation.RightVector)
		image.Rotation = rotation
	end

	local function castDown(from, direction)
		local exclude = { folder, character, model }
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.RespectCanCollide = true
		for _ = 1, 6 do
			params.FilterDescendantsInstances = exclude
			local hit = workspace:Raycast(from, direction, params)
			if not hit then return nil end
			if hit.Instance:IsA("Terrain") or hit.Instance.Transparency < 0.95 then
				return hit
			end
			table.insert(exclude, hit.Instance)
		end
		return nil
	end

	local function fallAndFade()
		local rng = Random.new()
		local position = carrier.Position
		local velocity = orientation.RightVector * rng:NextNumber(3, 5) + Vector3.new(0, 9, 0)
		local spin = rng:NextNumber(240, 380) * (rng:NextNumber() < 0.5 and -1 or 1)
		local startOffset = gui.StudsOffset
		rotation = rotation or image.Rotation

		-- sàn dự phòng nếu trong lúc rơi không bắt được va chạm
		local floorHit = castDown(position, Vector3.new(0, -500, 0))
		local floorY = floorHit and floorHit.Position.Y or position.Y - 8

		local time, landed = 0, false
		while not landed and carrier.Parent do
			local dt = math.min(CRender(), 0.05)
			time += dt
			velocity += Vector3.new(0, -35 * dt, 0)
			velocity = Vector3.new(velocity.X * (1 - 0.8 * dt), velocity.Y, velocity.Z * (1 - 0.8 * dt))

			local move = velocity * dt
			local hit = castDown(position, move + (move.Magnitude > 0 and move.Unit * 0.15 or Vector3.zero))
			if hit and hit.Normal.Y > 0.6 then
				position = hit.Position + Vector3.new(0, 0.15, 0)
				landed = true
			elseif hit then
				-- đụng tường/trần: trượt theo bề mặt
				velocity -= hit.Normal * velocity:Dot(hit.Normal)
				position = hit.Position + hit.Normal * 0.2
			else
				position += move
			end

			if position.Y <= floorY + 0.15 or time > 6 then
				position = Vector3.new(position.X, floorY + 0.15, position.Z)
				landed = true
			end

			carrier.Position = position
			gui.StudsOffset = startOffset:Lerp(Vector3.new(0, 0, 1), math.min(time / 0.8, 1))
			rotation += spin * dt
			image.Rotation = rotation
			updateSize(workspace.CurrentCamera)
		end

		-- nằm yên: xoay chậm dần về tư thế nghiêng tự nhiên
		local direction = spin > 0 and 1 or -1
		local target = math.ceil(rotation * direction / 360) * 360 * direction + rng:NextNumber(-15, 15)
		local from, settle = rotation, 0
		local startSettle = gui.StudsOffset
		while settle < 0.45 and carrier.Parent do
			settle += CRender()
			local a = 1 - (1 - math.min(settle / 0.45, 1)) ^ 3
			image.Rotation = from + (target - from) * a
			gui.StudsOffset = startSettle:Lerp(Vector3.new(0, 0, 1), a)
		end

		CWait(10)
		if not carrier.Parent then return end

		TweenService:Create(
			image,
			TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ ImageTransparency = 1 }
		):Play()
		CWait(2.6)
	end

	local controller = {}

	function controller.detach()
		detached = true
	end

	FireworksAlive += 1
	follow()

	task.spawn(function()
		local ok, err = pcall(function()
			while not detached and carrier.Parent and head:IsDescendantOf(workspace) do
				follow()
				CRender()
			end
			if carrier.Parent then
				fallAndFade() -- cả khi entity bị huỷ bất ngờ
			end
		end)
		if not ok then warn("[Hat]", err) end

		folder:Destroy()
		FireworksAlive -= 1
		HatSystems[model] = nil
	end)

	return controller
end

------------------------------------------------------------------
-- SCRIPT GỐC
------------------------------------------------------------------
local speed

if getgenv().FasterTrouble then
	speed = 1.25
else
	speed = 1
end

local function GetGitSound(GithubSnd, SoundName)
	local url = GithubSnd
	if not isfile(SoundName .. ".mp3") then
		writefile(SoundName .. ".mp3", game:HttpGet(url))
	end
	local sound = Instance.new("Sound")
	sound.SoundId = (getcustomasset or getsynasset)(SoundName .. ".mp3")
	return sound
end

local endfinished = GetGitSound("https://github.com/lynguyen26031993-design/-u/raw/refs/heads/main/shocker%20finish%20attack%20(1).mp3?raw=true", "ppclkkjsjsjhxjkxk")
local flyinnggg = GetGitSound("https://github.com/lynguyen26031993-design/-u/raw/refs/heads/main/virtual_vibes-electric-shock-404227%20(1).mp3?raw=true", "pppvplkdkjwjkkkc")

local function LoadModel(file, url)
	if not isfile(file) then
		writefile(file, game:HttpGet(url))
	end

	return game:GetObjects(getcustomasset(file))[1]
end

local ShockerTemplate = LoadModel(
	"shoocokkkdd",
	"https://github.com/lynguyen26031993-design/-u/raw/refs/heads/main/Place_131351567799504_Model_Shocknjder_1788101823.txt"
)

local LiveModifiers = ReplicatedStorage:WaitForChild("LiveModifiers")

local function getCharacter()
	local char = LocalPlayer.Character

	if not char or not char.Parent then
		char = LocalPlayer.CharacterAdded:Wait()
	end

	return char
end

local function getFlatDirection(cf)
	local look = cf.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)

	if flat.Magnitude < 0.001 then
		return Vector3.new(0, 0, -1)
	end

	return flat.Unit
end

local function getCameraDirection(target)
	local camera = workspace.CurrentCamera

	if camera then
		return getFlatDirection(camera.CFrame)
	end

	return getFlatDirection(target:GetPivot())
end

local function destroyHitbox(hitbox)
	if hitbox and hitbox.Parent then
		hitbox.CanQuery = false
		hitbox.CanTouch = false
		hitbox:Destroy()
	end
end

local function EndShocker(model, parent, hitbox)
	destroyHitbox(hitbox)

	if not model or not model.Parent then
		return
	end

	if HatSystems[model] then -- [HAT] tách mũ trước khi fade
		HatSystems[model].detach()
	end

	if FireworkSystems[model] then -- [FW]
		FireworkSystems[model].finale()
	end

	local endSound = Instance.new("Sound")
	endSound.Name = "ShockerEnd"
	endSound.SoundId = endfinished.SoundId
	endSound.Volume = 1
	endSound.PlaybackSpeed = 1
	endSound.Looped = false
	endSound.RollOffMinDistance = 10
	endSound.RollOffMaxDistance = 100
	endSound.RollOffMode = Enum.RollOffMode.InverseTapered
	endSound.Parent = parent
	TrackInstance(endSound)
	endSound:Play()

	CDebris(endSound, 5)

	local lights = {}
	local playingSounds = {}

	for _, obj in ipairs(model:GetDescendants()) do
		if obj:IsA("ParticleEmitter") then
			obj.Rate = 0

		elseif obj:IsA("Light") then
			obj.Enabled = true
			obj.Range = 20
			obj.Brightness = 5
			table.insert(lights, obj)

		elseif obj:IsA("Sound") and obj.Playing then
			table.insert(playingSounds, obj)
		end
	end

	CWait(0.01)

	if not model.Parent then
		return
	end

	for _, light in ipairs(lights) do
		if light.Parent then
			TweenService:Create(
				light,
				TweenInfo.new(
					0.65,
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.Out
				),
				{
					Range = 0,
					Brightness = 0
				}
			):Play()
		end
	end

	for _, sound in ipairs(playingSounds) do
		if sound.Parent then
			TweenService:Create(
				sound,
				TweenInfo.new(
					0.65,
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.Out
				),
				{
					PlaybackSpeed = 0
				}
			):Play()
		end
	end

	CWait(0.65)

	if model.Parent then
		for _, obj in ipairs(model:GetDescendants()) do
			if obj:IsA("Sound") then
				obj:Stop()

			elseif obj:IsA("Light") then
				obj.Enabled = false

			elseif obj:IsA("ParticleEmitter") then
				obj.Enabled = false
			end
		end

		model:Destroy()
	end
end

local function SpawnShocker(origin)
	local originPosition = origin:GetPivot().Position
	local direction = getCameraDirection(origin)

	local spawnPosition = originPosition + direction * 20

	local model = ShockerTemplate

	model.Parent = workspace

	local reverse = originPosition - spawnPosition
	local flatReverse = Vector3.new(
		reverse.X,
		0,
		reverse.Z
	)

	local facing

	if flatReverse.Magnitude < 0.001 then
		facing = Vector3.new(0, 0, -1)
	else
		facing = flatReverse.Unit
	end

	model:PivotTo(
		CFrame.lookAt(
			spawnPosition,
			spawnPosition + facing
		)
	)

	local base = model:WaitForChild("Base")

	base.Anchored = true
	base.CanCollide = false
	base.CanTouch = false
	base.CanQuery = false

	FireworkSystems[model] = CreateFireworks(model, origin) -- [FW]

	if not HatSystems[model] then -- [HAT]
		HatSystems[model] = CreateHat(model, origin)
	end

	return model
end

local function HookShocker(model, target)
	local base = model:WaitForChild("Base")

	local playSound = base:WaitForChild("PlaySound")
	local horrorScream = base:WaitForChild("HORROR SCREAM 15")

	local oldBodyPosition = base:FindFirstChild("BodyPosition")

	if oldBodyPosition then
		oldBodyPosition:Destroy()
	end

	local oldAttack = base:FindFirstChild("ShockerAttack")

	if oldAttack then
		oldAttack:Destroy()
	end

	local attackSound = Instance.new("Sound")
	attackSound.Name = "ShockerAttack"
	attackSound.SoundId = flyinnggg.SoundId
	attackSound.Volume = 1
	attackSound.PlaybackSpeed = 1
	attackSound.Looped = false
	attackSound.RollOffMinDistance = 10
	attackSound.RollOffMaxDistance = 100
	attackSound.RollOffMode = Enum.RollOffMode.InverseTapered
	attackSound.Parent = base

	TrackInstance(attackSound)
	TrackInstance(horrorScream) -- sau này bị chuyển sang SoundService

	local currentPosition = model:GetPivot().Position

	local hitbox = Instance.new("Part")
	hitbox.Name = "ShockerHitbox"
	hitbox.Shape = Enum.PartType.Ball
	hitbox.Size = Vector3.new(6, 6, 6)
	hitbox.Transparency = 1
	hitbox.Anchored = true
	hitbox.CanCollide = false
	hitbox.CanTouch = false
	hitbox.CanQuery = true
	hitbox.CFrame = CFrame.new(base.Position)
	hitbox.Parent = model

	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = {
		target
	}

	local reaction = tonumber(
		LiveModifiers:GetAttribute("ShockerReaction")
	)

	if not reaction or reaction <= 0 then
		reaction = 1
	end

	local reactionTime = 2 * reaction

	playSound.PlaybackSpeed = 0.7
	playSound:Play()

	local reactionTween = TweenService:Create(
		playSound,
		TweenInfo.new(
			reactionTime,
			Enum.EasingStyle.Linear
		),
		{
			PlaybackSpeed = 2
		}
	)

	reactionTween:Play()

	if FireworkSystems[model] then -- [FW]
		FireworkSystems[model].sync(playSound)
	end

	local elapsed = 0

	while elapsed < reactionTime do
		if not model.Parent or not target.Parent then
			reactionTween:Cancel()
			destroyHitbox(hitbox)

			if model.Parent then
				model:Destroy()
			end

			return
		end

		if target:GetAttribute("Hiding") == true
			and target:GetAttribute("EquippedCharm") == "Accursed" then

			reactionTween:Cancel()
			destroyHitbox(hitbox)

			model:Destroy()
			return
		end

		local dt = CRender()
		elapsed += dt

		local targetPosition = target:GetPivot().Position
		local direction = getCameraDirection(target)

		local wantedPosition =
			targetPosition + direction * 20

		currentPosition = currentPosition:Lerp(
			wantedPosition,
			1 - math.exp(-5 * dt)
		)

		local difference =
			targetPosition - currentPosition

		local flatDifference = Vector3.new(
			difference.X,
			0,
			difference.Z
		)

		local facing

		if flatDifference.Magnitude < 0.001 then
			facing = Vector3.new(0, 0, -1)
		else
			facing = flatDifference.Unit
		end

		model:PivotTo(
			CFrame.lookAt(
				currentPosition,
				currentPosition + facing
			)
		)

		hitbox.CFrame = CFrame.new(base.Position)
	end

	playSound.PlaybackSpeed = 2

	if target:GetAttribute("Hiding") == true then
		destroyHitbox(hitbox)
		model:Destroy()
		return
	end

	if target:FindFirstChild("Crucifix") then
		destroyHitbox(hitbox)
		model:Destroy()
		return
	end

	local targetPosition = target:GetPivot().Position

	local difference =
		model:GetPivot().Position - targetPosition

	local flatDifference = Vector3.new(
		difference.X,
		0,
		difference.Z
	)

	local direction

	if flatDifference.Magnitude < 0.001 then
		direction = Vector3.new(0, 0, -1)
	else
		direction = flatDifference.Unit
	end

	local startPosition =
		targetPosition + direction * 20

	local endPosition =
		targetPosition - direction * 20

	local movement =
		endPosition - startPosition

	local flatMovement = Vector3.new(
		movement.X,
		0,
		movement.Z
	)

	local facing

	if flatMovement.Magnitude < 0.001 then
		facing = Vector3.new(0, 0, -1)
	else
		facing = flatMovement.Unit
	end

	model:PivotTo(
		CFrame.lookAt(
			startPosition,
			startPosition + facing
		)
	)

	hitbox.CFrame = CFrame.new(base.Position)

	local speedModifier = tonumber(
		LiveModifiers:GetAttribute("ShockerSpeed")
	)

	if not speedModifier or speedModifier <= 0 then
		speedModifier = 1
	end

	local attackTime = 1 / (speedModifier * speed)

	attackSound.PlaybackSpeed = 1
	attackSound.TimePosition = 0
	attackSound:Play()

	if FireworkSystems[model] then -- [FW]
		FireworkSystems[model].attack()
	end

	TweenService:Create(
		attackSound,
		TweenInfo.new(
			attackTime,
			Enum.EasingStyle.Circular,
			Enum.EasingDirection.Out
		),
		{
			PlaybackSpeed = 0.7
		}
	):Play()

	horrorScream.Parent = SoundService
	horrorScream:Play()

	CDebris(
		horrorScream,
		math.max(
			horrorScream.TimeLength,
			1
		) + 5
	)

	local faces = base:FindFirstChild("Attachment")

	if faces then
		faces = faces:FindFirstChild("Faces")
	end

	if faces then
		for _, emitter in ipairs(faces:GetChildren()) do
			if emitter:IsA("ParticleEmitter") then
				emitter.Texture = "rbxassetid://16026109489"
				emitter.Size = NumberSequence.new(3)
			end
		end
	end

	local elapsedAttack = 0
	local hit = false

	while elapsedAttack < attackTime do
		if not model.Parent then
			destroyHitbox(hitbox)
			return
		end

		local dt = CRender()
		elapsedAttack += dt

		local alpha = math.clamp(
			elapsedAttack / attackTime,
			0,
			1
		)

		local eased = TweenService:GetValue(
			alpha,
			Enum.EasingStyle.Circular,
			Enum.EasingDirection.In
		)

		local position =
			startPosition:Lerp(
				endPosition,
				eased
			)

		model:PivotTo(
			CFrame.lookAt(
				position,
				position + facing
			)
		)

		hitbox.CFrame = CFrame.new(base.Position)

		local parts = workspace:GetPartsInPart(
			hitbox,
			overlap
		)

		if #parts > 0 then
			hit = true
			break
		end
	end

	destroyHitbox(hitbox)

	if hit then
		local humanoid = target:FindFirstChildOfClass("Humanoid")

		if humanoid and humanoid.Health > 0 then
			humanoid:TakeDamage(25)
		end
	end

	EndShocker(
		model,
		base,
		nil
	)
end

Character = getCharacter()

local shocker = SpawnShocker(Character)

if shocker then
	TrackInstance(shocker)
	StartCeaseWatcher(shocker) -- bắt đầu check getgenv().CeaseStop từ lúc spawn

	task.spawn(function()
		HookShocker(
			shocker,
			Character
		)
	end)
end
