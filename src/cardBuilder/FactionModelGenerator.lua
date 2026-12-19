-- Faction button for the card creator.
-- Click the object to make model cards for its faction only.
-- One copy of this file is shared by all 8 faction objects:
-- each object's script is just  require("cardBuilder/FactionModelGenerator")

-- Settings
local keywordToFetch="ALL"   -- "ALL" = every model in this faction; a keyword (e.g. "Nightmare") = only that keyword
local cardToFetch=""         -- a card name or library key: make just that one model (overrides keywordToFetch)
local alsoFactionBag=true    -- also put a copy in the faction bag, like Gen Model Cards does

-- Which faction each button object makes. Names must match faction="..." in The Library.
local factionByGuid = {
    ["e505d0"]="Resurrectionists",
    ["4f41f6"]="Explorer's Society",
    ["5c17c0"]="Neverborn",
    ["2d77e7"]="Outcasts",
    ["c10e87"]="Ten Thunders",
    ["b7a219"]="Arcanists",
    ["533474"]="Guild",
    ["448939"]="Bayou",
}

local objectLibary = {
    library="c78aef",
    modelCard="3ce58e",
    allBag="000888",
    factionBags={
        ["Guild"]="c98d47",
        ["Arcanists"]="fb3900",
        ["Resurrectionists"]="000839",
        ["Neverborn"]="88b910",
        ["Outcasts"]="d95ea4",
        ["Ten Thunders"]="64e45c",
        ["Bayou"]="11cdcb",
        ["Explorer's Society"]="313d9c",
    },
}

function onLoad(save_state)
    local faction = factionByGuid[self.getGUID()] or "?"
    self.createButton({
        label="Gen "..faction,        -- text on the button
        click_function="genFactionCards",
        tooltip="Make "..faction.." model cards",
        function_owner=self,
        position={0,0.2,0},             -- just above the token
        width=900,
        height=450,
        font_size=150,
        font_color={1,1,1,1},           -- white text
        color={0,0,0,0.75},             -- dark, slightly see-through
        })
end

function genFactionCards(_obj, _color, alt_click)
    local faction = factionByGuid[self.getGUID()]
    if faction==nil then
        broadcastToAll("This object ("..self.getGUID()..") isn't linked to a faction")
        return
    end

    local models = getObjectFromGUID(objectLibary.library).call("getModelLibrary")
    if models==nil then
        broadcastToAll("The Library returned no models. Check its script for errors.")
        return
    end

    local prototype = getObjectFromGUID(objectLibary.modelCard)
    local allBagPos = getObjectFromGUID(objectLibary.allBag).getPosition()
    local factionBagPos = getObjectFromGUID(objectLibary.factionBags[faction]).getPosition()
    local waitbase=5
    local wait=waitbase

    -- One model only
    local wanted = cardToFetch:match("^%s*(.-)%s*$")
    if wanted~="" then
        local model=findModel(models,wanted)
        if model==nil or model["faction"]~=faction then
            broadcastToAll("No "..faction.." model called '"..wanted.."' in The Library")
            return
        end
        addModel(prototype,model,allBagPos)
        broadcastToAll("Generating '"..model["name"].."'")
        return
    end

    -- Every model in this faction (optionally only one keyword)
    local keyword = keywordToFetch:match("^%s*(.-)%s*$")
    local count=0
    for key,model in pairs(models) do
        if model["faction"]==faction and (keyword=="ALL" or keyword=="" or hasKeyword(model["keywords"],keyword)) then
            count=count+1
            Wait.frames(function() addModel(prototype,model,allBagPos) end,wait)
            wait=wait+waitbase
            if alsoFactionBag then
                Wait.frames(function() addModel(prototype,model,factionBagPos) end,wait)
                wait=wait+waitbase
            end
        end
    end
    broadcastToAll("Generating "..count.." "..faction.." models")
end

-- Lowercase text with everything except letters and digits removed
function simplify(text)
    return (string.lower(text):gsub("[^%w]",""))
end

-- Find a model by library key or card name, ignoring case, spaces and punctuation
function findModel(models,wanted)
    wanted=simplify(wanted)
    for key,model in pairs(models) do
        if simplify(key)==wanted or simplify(model["name"])==wanted then
            return model
        end
    end
    return nil
end

-- True if the comma-separated keyword list contains keyword (case-insensitive, spaces ignored)
function hasKeyword(keywords,keyword)
    if keywords==nil then return false end
    for kw in string.gmatch(keywords,"[^,]+") do
        if string.lower(kw:match("^%s*(.-)%s*$"))==string.lower(keyword) then
            return true
        end
    end
    return false
end

function addModel(prototype,model,pos)
    local statCard = prototype.clone({position=pos})
    Wait.frames(function() statCard.call("createStatCard",model) end,1)
end
