-- On-screen status panel. Lives in gethui()/CoreGui so it is never part of a save.
--
-- It slides up when a save starts, can be dragged out of the way (UIDragDetector), eases its
-- bar every frame, and slides away when the save ends. The card carries a UIBlur so its backdrop
-- is frosted once Roblox releases UIBlur to game clients. As of December 2026 UIBlur is a
-- Studio-only beta: live clients create it but draw nothing, so the card is kept near-solid.
local Env = require("env")
local Promo = require("promo")
local Util = require("util")

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local UI = {}

local LINKS = { Promo.site, "sirmemehub.com", "robloxscripts.com", "scriptdumper.com", "exploitstrap.com" }

local ACCENT = Color3.fromRGB(150, 220, 120)
local ACCENT_SOFT = Color3.fromRGB(198, 240, 165)
local DANGER = Color3.fromRGB(235, 100, 100)
local TEXT = Color3.fromRGB(236, 238, 242)
local MUTED = Color3.fromRGB(150, 156, 168)
local CARD = Color3.fromRGB(16, 18, 23)
local TRACK = Color3.fromRGB(44, 48, 58)

local WIDTH, HEIGHT, PAD = 460, 106, 16
local PROMO_ROW = 22 -- added under the detail row when the save ends
local BOTTOM = -48 -- where the panel's bottom edge rests, from the bottom of the screen
local RIGHT_COLUMN = 130 -- width of the right-aligned time / link column
local LINK_MIN_WIDTH = 420 -- narrower panels (phones held upright) drop the corner link

local function font(name, fallback)
	local ok, value = pcall(function()
		return Enum.Font[name]
	end)
	return ok and value or fallback
end
local REGULAR = font("BuilderSans", Enum.Font.Gotham)
local MEDIUM = font("BuilderSansMedium", Enum.Font.GothamMedium)
local BOLD = font("BuilderSansBold", Enum.Font.GothamBold)

local function escape(text)
	return (string.gsub(tostring(text), "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }))
end

-- Whole seconds read calmer than "42.3s" while the numbers keep changing.
local function clock(seconds)
	seconds = math.max(0, seconds)
	if seconds < 60 then
		return string.format("%ds", math.floor(seconds))
	end
	return string.format("%dm %02ds", math.floor(seconds / 60), math.floor(seconds % 60))
end

local function tween(instance, seconds, style, direction, goal)
	local ok, created = pcall(TweenService.Create, TweenService, instance, TweenInfo.new(seconds, style, direction), goal)
	if not ok then
		return nil
	end
	created:Play()
	return created
end

local function label(parent, position, size, textSize, face, color, alignment)
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = position
	text.Size = size
	text.Font = face
	text.TextSize = textSize
	text.TextColor3 = color
	text.TextXAlignment = alignment or Enum.TextXAlignment.Left
	text.TextTruncate = Enum.TextTruncate.AtEnd
	text.Text = ""
	text.Parent = parent
	return text
end

local function textWidth(text, size, face)
	local ok, bounds = pcall(TextService.GetTextSize, TextService, text, size, face, Vector2.new(2000, 100))
	return ok and bounds.X or #text * size * 0.55
end

local function rounded(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = instance
end

function UI.open(version)
	local ok, parts = pcall(function()
		local parent, unprotected = Env.guiParent()
		local gui = Instance.new("ScreenGui")
		gui.Name = game:GetService("HttpService"):GenerateGUID(false)
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 1000000
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		if unprotected and Env.protectgui then
			pcall(Env.protectgui, gui)
		end

		-- root is what moves (slide, drag) and grows; card is what is drawn.
		local root = Instance.new("Frame")
		root.AnchorPoint = Vector2.new(0.5, 1)
		root.Position = UDim2.new(0.5, 0, 1, HEIGHT + 24) -- just below the screen until it slides up
		root.Size = UDim2.new(1, -24, 0, HEIGHT)
		root.BackgroundTransparency = 1
		root.Parent = gui
		local narrow = Instance.new("UISizeConstraint")
		narrow.MaxSize = Vector2.new(WIDTH, math.huge)
		narrow.Parent = root
		pcall(function()
			local drag = Instance.new("UIDragDetector")
			drag.Parent = root
			pcall(function()
				drag.BoundingUI = gui
			end)
		end)

		local card = Instance.new("Frame")
		card.Size = UDim2.fromScale(1, 1)
		card.BackgroundColor3 = CARD
		card.BackgroundTransparency = 0.05 -- near-solid: busy game UI behind would show through more
		card.BorderSizePixel = 0
		card.Parent = root
		rounded(card, UDim.new(0, 12))
		local stroke = Instance.new("UIStroke")
		stroke.Color = ACCENT
		stroke.Transparency = 0.72
		stroke.Parent = card
		local shade = Instance.new("UIGradient")
		shade.Rotation = 90
		shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
		shade.Parent = card
		pcall(function()
			Instance.new("UIBlur").Parent = card
		end)

		local dot = Instance.new("Frame")
		dot.Position = UDim2.fromOffset(PAD, 18)
		dot.Size = UDim2.fromOffset(8, 8)
		dot.BackgroundColor3 = ACCENT
		dot.BorderSizePixel = 0
		dot.Parent = card
		rounded(dot, UDim.new(1, 0))
		local title = label(card, UDim2.fromOffset(PAD + 16, 12), UDim2.new(1, -(2 * PAD + 16 + RIGHT_COLUMN), 0, 20), 16, BOLD, TEXT)
		title.RichText = true
		title.Text = string.format('SaveInstance <font color="#%s">420</font> Edition  <font color="#%s" size="13">%s</font>',
			ACCENT:ToHex(), MUTED:ToHex(), escape(version))
		local link = label(card, UDim2.new(1, -(PAD + RIGHT_COLUMN), 0, 12), UDim2.fromOffset(RIGHT_COLUMN, 20), 13, REGULAR, MUTED,
			Enum.TextXAlignment.Right)
		link.Text = LINKS[1]
		local function fitHeader()
			local wide = root.AbsoluteSize.X >= LINK_MIN_WIDTH
			link.Visible = wide
			title.Size = UDim2.new(1, -(2 * PAD + 16 + (wide and RIGHT_COLUMN or 0)), 0, 20)
		end
		root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitHeader)
		fitHeader()

		local phase = label(card, UDim2.fromOffset(PAD, 38), UDim2.new(1, -(2 * PAD + 70), 0, 20), 15, MEDIUM, TEXT)
		phase.Text = "Starting..."
		local percent = label(card, UDim2.new(1, -(PAD + 70), 0, 38), UDim2.fromOffset(70, 20), 15, BOLD, ACCENT,
			Enum.TextXAlignment.Right)

		local track = Instance.new("Frame")
		track.Position = UDim2.fromOffset(PAD, 64)
		track.Size = UDim2.new(1, -2 * PAD, 0, 6)
		track.BackgroundColor3 = TRACK
		track.BorderSizePixel = 0
		track.ClipsDescendants = true
		track.Parent = card
		rounded(track, UDim.new(1, 0))
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = Color3.new(1, 1, 1)
		fill.BorderSizePixel = 0
		fill.Visible = false
		fill.Parent = track
		rounded(fill, UDim.new(1, 0))
		local fillColor = Instance.new("UIGradient")
		fillColor.Color = ColorSequence.new(ACCENT, ACCENT_SOFT)
		fillColor.Parent = fill
		-- While a stage has no count yet (streaming in, collecting), a glow sweeps across the track.
		local sweep = Instance.new("Frame")
		sweep.Size = UDim2.fromScale(0.3, 1)
		sweep.BackgroundColor3 = ACCENT
		sweep.BorderSizePixel = 0
		sweep.Parent = track
		local sweepFade = Instance.new("UIGradient")
		sweepFade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		sweepFade.Parent = sweep

		local detail = label(card, UDim2.fromOffset(PAD, 78), UDim2.new(1, -(2 * PAD + RIGHT_COLUMN), 0, 16), 13, REGULAR, MUTED)
		local elapsed = label(card, UDim2.new(1, -(PAD + RIGHT_COLUMN), 0, 78), UDim2.fromOffset(RIGHT_COLUMN, 16), 13, REGULAR,
			MUTED, Enum.TextXAlignment.Right)
		local promo = label(card, UDim2.fromOffset(PAD, 100), UDim2.new(1, -2 * PAD, 0, 16), 13, MEDIUM, ACCENT)
		promo.TextTransparency = 1
		promo.Visible = false

		gui.Parent = parent
		return {
			gui = gui, root = root, dot = dot, link = link, phase = phase, percent = percent, fill = fill,
			fillColor = fillColor, sweep = sweep, detail = detail, elapsed = elapsed, promo = promo,
		}
	end)
	if not ok then
		return nil
	end

	local opened = os.clock()
	local state = {
		phase = nil,
		phaseStart = opened,
		target = nil, -- fraction the bar eases toward; nil while the stage has no count
		shown = 0,
		running = true,
		eta = nil,
		lastSet = 0,
		lastTick = 0,
		linkIndex = 1,
		lastLink = opened,
	}

	-- The time text sits right of the detail row; the detail gets all the width the time does not.
	local rightText = nil
	local function setRight(text)
		if text == rightText then
			return
		end
		rightText = text
		parts.elapsed.Text = text
		local reserved = text == "" and 0 or textWidth(text, 13, REGULAR) + 12
		parts.detail.Size = UDim2.new(1, -(2 * PAD + reserved), 0, 16)
	end

	local function frame(dt)
		local now = os.clock()
		if state.target then
			state.shown += (state.target - state.shown) * math.min(1, dt * 12)
			parts.fill.Size = UDim2.fromScale(state.shown, 1)
		elseif state.running then
			parts.sweep.Position = UDim2.fromScale(-0.3 + ((now * 0.75) % 1) * 1.3, 0)
		end
		if state.running then
			parts.dot.BackgroundTransparency = 0.25 + 0.25 * (1 + math.sin(now * 5))
			if not state.eta and now - state.lastTick > 0.25 then
				state.lastTick = now
				setRight(clock(now - opened))
			end
		end
		if now - state.lastLink > 4 then
			state.lastLink = now
			state.linkIndex = state.linkIndex % #LINKS + 1
			parts.link.Text = LINKS[state.linkIndex]
		end
	end
	local connection = RunService.RenderStepped:Connect(function(dt)
		pcall(frame, dt)
	end)
	tween(parts.root, 0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, { Position = UDim2.new(0.5, 0, 1, BOTTOM) })

	local ui = {}

	-- phase: stage name. done/total: progress, or nil for a stage without a count.
	-- detail: extra text after the count. eta: seconds left, when the caller knows better.
	function ui.set(phase, done, total, detail, eta)
		local now = os.clock()
		local newPhase = phase ~= state.phase
		if not newPhase and now - state.lastSet < 0.1 then
			return
		end
		state.lastSet = now
		local fraction = total and total > 0 and math.clamp((done or 0) / total, 0, 1) or nil
		if newPhase or (fraction and state.target and fraction < state.target - 0.05) then
			-- A new stage, or the same stage starting over (the retry pass): restart the clock and
			-- jump the bar back instead of easing it backwards.
			state.phase = phase
			state.phaseStart = now
			state.shown = 0
		end
		if fraction and not eta and fraction > 0.02 and fraction < 1 and now - state.phaseStart > 3 then
			eta = (now - state.phaseStart) * (1 - fraction) / fraction
		end
		state.eta = eta
		state.target = fraction
		pcall(function()
			parts.fill.Visible = fraction ~= nil
			parts.sweep.Visible = fraction == nil
			parts.phase.Text = phase
			parts.percent.Text = fraction and string.format("%d%%", math.floor(fraction * 100)) or ""
			local text = {}
			if fraction then
				table.insert(text, Util.formatCount(done or 0) .. " / " .. Util.formatCount(total))
			end
			if detail and detail ~= "" then
				table.insert(text, detail)
			end
			parts.detail.Text = table.concat(text, "  ·  ")
			if eta then
				setRight("about " .. clock(eta) .. " left")
			end
		end)
	end

	-- headline: "Saved ..." or "Save failed". right: shown opposite the headline. detail: the
	-- file path or the error, on the full width of the row under the bar.
	function ui.finish(success, headline, right, detail)
		state.running = false
		state.eta = nil
		state.target = 1
		pcall(function()
			parts.sweep.Visible = false
			parts.fill.Visible = true
			parts.fillColor.Color = success and ColorSequence.new(ACCENT, ACCENT_SOFT) or ColorSequence.new(DANGER)
			parts.dot.BackgroundColor3 = success and ACCENT or DANGER
			parts.dot.BackgroundTransparency = 0
			parts.phase.TextColor3 = success and TEXT or DANGER
			parts.phase.Text = headline
			parts.percent.TextColor3 = MUTED
			parts.percent.Text = right or ""
			setRight("")
			parts.detail.Text = detail or ""
			parts.promo.Text = success and Promo.panel or Promo.panelFailed
			parts.promo.Visible = true
			tween(parts.root, 0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, { Size = UDim2.new(1, -24, 0, HEIGHT + PROMO_ROW) })
			tween(parts.promo, 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { TextTransparency = 0 })
		end)
	end

	function ui.close(delay)
		task.delay(delay or 0, function()
			pcall(function()
				local position = parts.root.Position
				local away = tween(parts.root, 0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.In,
					{ Position = UDim2.new(position.X.Scale, position.X.Offset, 1, parts.root.AbsoluteSize.Y + 24) })
				if away then
					away.Completed:Wait()
				end
			end)
			pcall(function()
				connection:Disconnect()
			end)
			pcall(parts.gui.Destroy, parts.gui)
		end)
	end

	return ui
end

return UI
