local _, addon = ...

-- Live scans and the demo use the same roster shape. Never shorten the
-- identity used in messages just because a first name is unique right now.
function addon.BuildRoster(kind, members)
    local roster = { kind = kind, members = members, byID = {}, byName = {}, paladins = {} }
    local counts = {}
    for _, member in ipairs(members) do
        member.id = member.guid or member.name
        roster.byID[member.id] = member
        roster.byName[member.name] = member
        if member.class == "PALADIN" then
            table.insert(roster.paladins, member)
        end
        local first = member.name:match("^[^ %-]+") or member.name
        member.display = first
        counts[first] = (counts[first] or 0) + 1
        if member.isPlayer then roster.player = member end
    end
    for _, member in ipairs(members) do
        if counts[member.display] > 1 then member.display = member.name end
    end
    return roster
end

local function readable(value)
    if not issecretvalue(value) then return value end
end

local function readMember(unit)
    local name = readable(GetUnitName(unit, true))
    local _, class = UnitClass(unit)
    if not name or name == "" or not readable(class) then return end
    return {
        unit = unit,
        guid = readable(UnitGUID(unit)),
        name = name,
        class = class,
        role = readable(UnitGroupRolesAssigned(unit)) or "NONE",
        isPlayer = readable(UnitIsUnit(unit, "player")),
        leader = readable(UnitIsGroupLeader(unit)),
        assistant = readable(UnitIsGroupAssistant(unit)),
    }
end

function addon.ScanRoster()
    local raid = IsInRaid()
    local count = raid and GetNumGroupMembers() or GetNumSubgroupMembers()
    local members = {}
    for i = raid and 1 or 0, count do
        local unit = i == 0 and "player" or (raid and "raid" or "party") .. i
        local member = readMember(unit)
        if member then
            if raid then
                local _, _, subgroup = GetRaidRosterInfo(i)
                member.subgroup = readable(subgroup)
            end
            members[#members + 1] = member
        end
    end
    return addon.BuildRoster(raid and "raid" or count > 0 and "party" or "solo", members)
end

function addon.PrintRoster(roster)
    addon.Print(("%s: %d players, %d paladins"):format(
        roster.kind, #roster.members, #roster.paladins))
    for _, member in ipairs(roster.members) do
        local rank = member.leader and " leader" or member.assistant and " assistant" or ""
        print(("%s - %s %s%s"):format(member.name, member.class, member.role, rank))
    end
end
