-- Friendly targeted emotes from the WoW Wiki list. Slash aliases share one token.
local emotes = {
    "THANK", "APPLAUD", "CHEER", "CLAP", "COMMEND", "CONGRATULATE", "PRAISE",
    "AMAZE", "WHOA", "HAPPY", "HIGHFIVE", "SMILE", "DRINK",
    "BOW", "CURTSEY", "SALUTE",
}
local recent = {}
local buffIDs = {}

for _, ranks in ipairs({
    { 1126, 5232, 6756, 5234, 8907, 9884, 9885, 21849, 21850 }, -- Mark / Gift of the Wild
    { 467, 782, 1075, 8914, 9756, 9910 }, -- Thorns
    { 1459, 1460, 1461, 10156, 10157, 23028 }, -- Arcane Intellect / Brilliance
    { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 }, -- Fortitude
    { 14752, 14818, 14819, 27841, 27681 }, -- Divine Spirit / Prayer of Spirit
    { 976, 10957, 10958, 27683 }, -- Shadow Protection
    { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916 }, -- Blessing of Might
    { 19742, 19850, 19852, 19853, 19854, 25290, 25894, 25918 }, -- Blessing of Wisdom
    { 20217, 25898 }, -- Blessing of Kings
    { 1038, 25895 }, -- Blessing of Salvation
    { 19977, 19978, 19979, 25890 }, -- Blessing of Light
    { 20911, 20912, 20913, 20914, 25899 }, -- Blessing of Sanctuary
}) do
    for _, id in ipairs(ranks) do
        buffIDs[id] = true
    end
end

local snapshot
local inCombat
local debugEnabled

local function Report(message)
    print("Kudos: " .. message)
end

local function Trace(message)
    if debugEnabled then Report(message) end
end

local function IsSecret(value)
    return issecretvalue and issecretvalue(value)
end

local function CasterGUID(instance, unit)
    -- An out-of-party caster can have a GUID even when the aura has no sourceUnit.
    if C_UnitAuras.GetAuraCasterGUID and not IsSecret(instance) and instance then
        local guid = C_UnitAuras.GetAuraCasterGUID("player", instance)
        if not IsSecret(guid) and guid then return guid end
    end
    if not IsSecret(unit) and unit then
        local guid = UnitGUID(unit)
        if not IsSecret(guid) then return guid end
    end
end

local function CasterName(guid)
    if not GetPlayerInfoByGUID then return end
    local _, _, _, _, _, name, realm = GetPlayerInfoByGUID(guid)
    if IsSecret(name) or IsSecret(realm) or not name or name == "" then return end
    return realm and realm ~= "" and (name .. "-" .. realm) or name
end

local function MatchingToken(unit, guid)
    if IsSecret(unit) or not unit then return end
    local unitGUID = UnitGUID(unit)
    if not IsSecret(unitGUID) and unitGUID == guid then return unit end
end

local function ThankCaster(instance, unit)
    local guid = CasterGUID(instance, unit)
    local playerGUID = UnitGUID("player")
    if not guid or IsSecret(playerGUID) or not playerGUID then
        Trace("Skipped: WoW did not identify the caster (no usable aura GUID or source unit).")
        return
    end
    if guid == playerGUID or not guid:match("^Player%-") then
        Trace("Skipped: self-cast or not from another player.")
        return
    end

    -- Reserve this caster while the emote is pending and during the cooldown.
    if recent[guid] then
        Trace("Skipped: emote already pending or on cooldown for this caster.")
        return
    end
    recent[guid] = true
    Trace("Caster GUID found; waiting 1 second.")
    C_Timer.After(1, function()
        if not inCombat and not InCombatLockdown() then
            -- The original token (e.g. mouseover) may now point at someone else.
            local target = MatchingToken(unit, guid)
                or (UnitTokenFromGUID and MatchingToken(UnitTokenFromGUID(guid), guid))
                or CasterName(guid)
            if target then
                local emote = emotes[math.random(#emotes)]
                Trace("Requesting " .. emote .. " at " .. target .. ".")
                DoEmote(emote, target)
                C_Timer.After(10, function() recent[guid] = nil end)
                return
            end
            Trace("Skipped: caster GUID found, but WoW returned no matching unit or character name.")
        else
            Trace("Skipped: entered combat during the delay.")
        end
        recent[guid] = nil
    end)
end

local function CanScan()
    -- Forever blocks the combat-log event and can hide aura data in combat.
    return not (inCombat or InCombatLockdown()
        or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()))
end

local function ScanBuffs(respond)
    if not CanScan() then
        if snapshot then Trace("Aura tracking paused: combat or restricted aura data.") end
        snapshot = nil
        return
    end

    local current = {}
    for i = 1, 255 do
        local aura = C_UnitAuras.GetBuffDataByIndex("player", i)
        if not aura then break end
        local spell, instance, expires = aura.spellId, aura.auraInstanceID, aura.expirationTime
        if not IsSecret(spell) and spell and buffIDs[spell]
            and not IsSecret(instance) and instance and not IsSecret(expires) then
            expires = expires or 0
            current[instance] = expires
            if respond and snapshot then
                local previous = snapshot[instance]
                -- Refreshes can extend the expiration without changing the instance ID.
                if previous == nil or expires > previous then
                    Trace("Detected buff " .. spell .. (previous and " (refreshed)." or " (new)."))
                    ThankCaster(instance, aura.sourceUnit)
                end
            end
        end
    end
    snapshot = current
end

local frame = CreateFrame("Frame")
frame:RegisterUnitEvent("UNIT_AURA", "player")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        inCombat = true
        snapshot = nil
        Trace("Aura tracking paused: combat.")
    elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then
        inCombat = false
        ScanBuffs(false)
    else
        ScanBuffs(true)
    end
end)

SLASH_KUDOS1 = "/kudos"
SlashCmdList.KUDOS = function(message)
    if message:match("^%s*debug%s*$") then
        debugEnabled = not debugEnabled
        Report(debugEnabled and "Debug on. Have someone buff you again." or "Debug off.")
    elseif not CanScan() then
        Report("Loaded, but aura tracking is paused in combat or while aura data is restricted.")
    else
        Report("Loaded. Active buffs (use /kudos debug to trace new buffs):")
        for i = 1, 255 do
            local aura = C_UnitAuras.GetBuffDataByIndex("player", i)
            if not aura then break end
            local name, spell, source = aura.name, aura.spellId, aura.sourceUnit
            if not IsSecret(spell) and spell then
                local label = not IsSecret(name) and name or "Unknown buff"
                local guid = CasterGUID(aura.auraInstanceID, source)
                local caster = guid and (MatchingToken(source, guid) or CasterName(guid) or "GUID only")
                    or "unavailable"
                Report(string.format("%s [%d] — %s; caster: %s", label, spell,
                    buffIDs[spell] and "tracked" or "not tracked", caster))
            end
        end
    end
end
