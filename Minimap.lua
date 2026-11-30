-- T05Calc - The minimap button: the addon's coin on the edge of the minimap. A click opens the window, a drag moves it round the
-- minimap, and /t05 minimap hides it. It is made from the game's own ring textures and needs no library; if LibDBIcon is already
-- loaded (many addons bring it), the button is registered with it instead, so a minimap button bar can collect it, and is not made twice.

local ADDON, T05 = ...

local rad, deg, cos, sin = math.rad, math.deg, math.cos, math.sin
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end -- the game's Lua has atan2, newer Luas have atan(y, x)

local ICON = "Interface\\AddOns\\T05Calc\\Media\\minimap"
local DEFAULT_ANGLE = 215 -- degrees, counter-clockwise from the right: the lower left of the minimap

function T05:MinimapSettings()
	T05CalcDB.minimap = T05CalcDB.minimap or {}
	return T05CalcDB.minimap
end

local function place(button)
	local angle = rad(T05:MinimapSettings().angle or DEFAULT_ANGLE)
	local radius = Minimap:GetWidth() / 2 + 5
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", cos(angle) * radius, sin(angle) * radius)
end

local function follow(self)
	-- the button can be let go while it is off the minimap, and then no drag-stop comes
	if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then self:SetScript("OnUpdate", nil); return end
	local mx, my = Minimap:GetCenter()
	local px, py = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	T05:MinimapSettings().angle = deg(atan2(py / scale - my, px / scale - mx)) % 360
	place(self)
end

local function tooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText("T0.5 Calc", 1, 0.82, 0)
	local ok, left = pcall(function()
		local r = T05:Report(T05:PlayerClass(), T05:PlayerFaction())
		return r.totalBest
	end)
	if ok and left then GameTooltip:AddLine("Left to pay: " .. T05:Money(left), 1, 1, 1) end
	GameTooltip:AddLine("Click: open or close the window", 0.7, 0.7, 0.7)
	GameTooltip:AddLine("Drag: move this button round the minimap", 0.7, 0.7, 0.7)
	GameTooltip:Show()
end

function T05:CreateMinimapButton()
	if self.minimapButton then return self.minimapButton end
	local b = CreateFrame("Button", "T05CalcMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	b.background = b:CreateTexture(nil, "BACKGROUND")
	b.background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	b.background:SetSize(20, 20)
	b.background:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -5)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexture(ICON)
	b.icon:SetSize(20, 20)
	b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -5)
	b.border = b:CreateTexture(nil, "OVERLAY")
	b.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	b.border:SetSize(53, 53)
	b.border:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)

	b:SetScript("OnClick", function() T05.UI:Toggle() end)
	b:SetScript("OnEnter", tooltip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnDragStart", function(self)
		GameTooltip:Hide()
		self:LockHighlight()
		self:SetScript("OnUpdate", follow)
	end)
	b:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
		self:UnlockHighlight()
	end)
	place(b)
	self.minimapButton = b
	return b
end

-- /t05 minimap: hide the button, or show it again
function T05:ToggleMinimapButton()
	local settings = self:MinimapSettings()
	settings.hide = not settings.hide
	if self.dbIcon then
		if settings.hide then self.dbIcon:Hide("T05Calc") else self.dbIcon:Show("T05Calc") end
	elseif settings.hide then
		if self.minimapButton then self.minimapButton:Hide() end
	else
		self:CreateMinimapButton():Show()
	end
	self:Print("Minimap button: " .. (settings.hide and "hidden. /t05 minimap shows it again." or "shown."))
end

-- Called at login: a data object for the displays that want one (Titan Panel, ChocolateBar), LibDBIcon's button if it is loaded, and
-- otherwise the button made here.
function T05:SetupLauncher()
	local settings = self:MinimapSettings()
	local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
	local dbIcon = LibStub and LibStub("LibDBIcon-1.0", true)
	local object
	if LDB then
		object = LDB:NewDataObject("T05Calc", {
			type = "launcher",
			text = "T0.5",
			icon = ICON,
			OnClick = function() T05.UI:Toggle() end,
			OnTooltipShow = function(tt)
				tt:AddLine("T0.5 Calc")
				tt:AddLine("Click: open or close the window", 1, 1, 1)
			end,
		})
	end
	if object and dbIcon then
		dbIcon:Register("T05Calc", object, settings)
		self.dbIcon = dbIcon
	elseif not settings.hide then
		self:CreateMinimapButton()
	end
end
