--- Configuration table.
CONSTANTS = {
  blueZones = {}, -- Blue player zones configuration table.
  redZones = {}, -- Blue player zones configuration table.
  bgColor = "#00000000", -- string: Panel background color.
  buttonColor = "#ffffff", -- string: Button background color.
  textFontColor = "#ffffff", -- string: Text color.
  buttonFontColor = "#000000", -- string: Button text color.
  fontSize = 75, -- number: Font size.
  spreadDistance = 3,
}
--- Blue player zones configuration table.
CONSTANTS.blueZones = {
  deckZone = "502932", -- string: GUID of a deck scripting zone.
  discardZone = "1e8c61", -- string: GUID of a discard scripting zone.
  flippingZone = "83a171", -- string: GUID of a flipping scripting zone.
  conflictZone = "31e7ff", -- string: GUID of a conflict scripting zone.
  removedZone = "a1b94b", -- string: GUID of a conflict scripting zone.
  empowermentZone = "5bc572", -- string: GUID of a empowerment scripting zone.
}

--- Red player zones configuration table.
CONSTANTS.redZones = {
  deckZone = "8138b3", -- string: GUID of a deck scripting zone.
  discardZone = "572b26", -- string: GUID of a discard scripting zone.
  flippingZone = "4101c7", -- string: GUID of a flipping scripting zone.
  conflictZone = "febe4d", -- string: GUID of a conflict scripting zone.
  removedZone = "566809", -- string: GUID of a conflict scripting zone.
  empowermentZone = "df38a2", -- string: GUID of a empowerment scripting zone.
}

--- Variables table.
-- Do not modify!
VARIABLES = {
  validation = true,
  zones = {},
  flipping = false, -- bool: Set true while flipping.
  number = 0,
  cardsInMotion = 0,
  cardsArrived = 0,
  modifier = 0,
  positionInFlippingZone = Vector({0,0,0}),
  finishedDiscard = false,
  finishedReshuffle = false, 
  finishedRemoved = false,
  stopLogging = false,
  log = "",
  visitingEmpowermentZone = nil,
  visitingDuelZone = nil,
  player = nil,
  playerColor = ""
}

--- Zones object table.
VARIABLES.zones = {
}

--- Loads saved data.
-- TTS API Called when an object is loaded or spawned.
-- resets panel.
-- @see onResetAll
function onLoad(_)
  createUI()
  validateZones()
  if VARIABLES.validation then
    Undo_Init()
  end
end

--- Validated all zones from constants table.
-- @treturn bool Validation result.
function validateZones()
  VARIABLES.validation = true
  local rotation = self.getRotation()

  if rotation.y > 45 and rotation.y < 135 then
    VARIABLES.playerColor = "Blue"
    for k, v in pairs(CONSTANTS.blueZones) do
      local obj = getObjectFromGUID(v)
      if (obj ~= nil) then
        VARIABLES.zones[k] = obj 
        VARIABLES.validation = VARIABLES.validation and true
      else
        VARIABLES.validation = VARIABLES.validation and false
      end
    end
    if VARIABLES.validation == false then
      VARIABLES.log = "| Blue Zones Validation Error! |"
      logAction()
      return validation
    end

    local flippingZonePosition = VARIABLES.zones.flippingZone.getPosition()
    local position = Vector(0,0,0)
    
    position = flippingZonePosition
    position.z = position.z + VARIABLES.zones.flippingZone.getScale().z/2 - 1.8

    VARIABLES.positionInFlippingZone = position
  else
    VARIABLES.playerColor = "Red"
    for k, v in pairs(CONSTANTS.redZones) do
      local obj = getObjectFromGUID(v)
      if (obj ~= nil) then
        VARIABLES.zones[k] = obj 
        VARIABLES.validation = VARIABLES.validation and true
      else
        VARIABLES.validation = VARIABLES.validation and false
      end
    end
    if VARIABLES.validation == false then
      VARIABLES.log = "| Red Zones Validation Error! |"
      logAction()
      return validation
    end

    local flippingZonePosition = VARIABLES.zones.flippingZone.getPosition()
    local position = Vector(0,0,0)
    
    position = flippingZonePosition
    position.z = position.z - VARIABLES.zones.flippingZone.getScale().z/2 + 1.8

    VARIABLES.positionInFlippingZone = position
  end

  return validation
end

--- Creates UI on the panel.
function createUI()
  local scale = self.getScale()  
  local thickness = self.getCustomObject().thickness
  local validation = ""
  local flipSection = {}
  local modifier = ""

  if VARIABLES.validation then
    if VARIABLES.modifier > 0 then
      modifier = "+" .. VARIABLES.modifier
    else
      modifier = VARIABLES.modifier
    end
    local buttonHeight = 200

    flipSection = {
      tag = "VerticalLayout",
      attributes = {
        childForceExpandHeight = "false",
        childForceExpandWidth = "true",
        childAlignment = "MiddleCenter",
      },
      children = {        
        {
          tag = "HorizontalLayout",
          attributes = {
            childForceExpandHeight = "false",
            childForceExpandWidth = "true",
            padding = "0 0 30 0",
            childAlignment = "MiddleCenter",
          },   
          children = {
            {
              tag = "Button",
              attributes = {
                id = "flipButton-3" .. self.getGUID(),
                text = "---",
                onClick = "onFlip",
                fontSize = math.floor(CONSTANTS.fontSize+15),
                fontColor = CONSTANTS.buttonFontColor,
                color = CONSTANTS.buttonColor,
                fontStyle = "bold",
                
                minHeight = buttonHeight,
                --minWidth = 260,
              },
            },
            {
              tag = "Button",
              attributes = {
                id = "flipButton-2" .. self.getGUID(),
                text = "--",
                onClick = "onFlip",
                fontSize = math.floor(CONSTANTS.fontSize+15),
                fontColor = CONSTANTS.buttonFontColor,
                color = CONSTANTS.buttonColor,
                fontStyle = "bold",
                
                minHeight = buttonHeight,
                --minWidth = 260,
              },
            },
            {
              tag = "Button",
              attributes = {
                id = "flipButton-1" .. self.getGUID(),
                text = "-",
                onClick = "onFlip",
                fontSize = math.floor(CONSTANTS.fontSize+15),
                fontColor = CONSTANTS.buttonFontColor,
                color = CONSTANTS.buttonColor,
                fontStyle = "bold",
                
                minHeight = buttonHeight,
                --minWidth = 260,
              },
            },
            {
              tag = "Button",
              attributes = {
                id = "flipButton0" .. self.getGUID(),
                text = "FLIP",
                onClick = "onFlip",
                fontSize = math.floor(CONSTANTS.fontSize+15),
                fontColor = CONSTANTS.buttonFontColor,
                color = CONSTANTS.buttonColor,
                fontStyle = "bold",
                
                minHeight = buttonHeight,
                --minWidth = 520,
              },
            },
            {
              tag = "Button",
              attributes = {
                id = "flipButton1" .. self.getGUID(),
                text = "+",
                onClick = "onFlip",
                fontSize = math.floor(CONSTANTS.fontSize+15),
                fontColor = CONSTANTS.buttonFontColor,
                color = CONSTANTS.buttonColor,
                fontStyle = "bold",
                
                minHeight = buttonHeight,
                --minWidth = 260,
              },
            },
            {
              tag = "Button",
              attributes = {
                id = "flipButton2" .. self.getGUID(),
                text = "++",
                onClick = "onFlip",
                fontSize = math.floor(CONSTANTS.fontSize+15),
                fontColor = CONSTANTS.buttonFontColor,
                color = CONSTANTS.buttonColor,
                fontStyle = "bold",
                
                minHeight = buttonHeight,
                --minWidth = 260,
              },
            },
            {
              tag = "Button",
              attributes = {
                id = "flipButton3" .. self.getGUID(),
                text = "+++",
                onClick = "onFlip",
                fontSize = math.floor(CONSTANTS.fontSize+15),
                fontColor = CONSTANTS.buttonFontColor,
                color = CONSTANTS.buttonColor,
                fontStyle = "bold",
                
                minHeight = buttonHeight,
                --minWidth = 260,
              },
            },          
          },       
        },
        {
          tag = "HorizontalLayout",
          attributes = {
            childForceExpandHeight = "false",
            childForceExpandWidth = "true",
            padding = "0 0 30 0",
            childAlignment = "MiddleCenter",
          },   
          children = {
            {
              tag = "Button",
              attributes = {
                id = "undoButton" .. self.getGUID(),
                text = "UNDO",
                onClick = "onUndo",
                fontSize = math.floor(CONSTANTS.fontSize+15),
                fontColor = CONSTANTS.buttonFontColor,
                color = CONSTANTS.buttonColor,
                fontStyle = "bold",
                minHeight = buttonHeight,
                minWidth = 540,
              },
            },
            {
              tag = "Button",
              attributes = {
                id = "discardButton" .. self.getGUID(),
                text = "DISCARD",
                onClick = "onDiscard",
                fontSize = math.floor(CONSTANTS.fontSize+15),
                fontColor = CONSTANTS.buttonFontColor,
                color = CONSTANTS.buttonColor,
                fontStyle = "bold",
                minHeight = buttonHeight,
                minWidth = 540,
              },
            }, 
            {
              tag = "Button",
              attributes = {
                id = "reshuffleButton" .. self.getGUID(),
                text = "RESHUFFLE",
                onClick = "onReshuffle",
                fontSize = math.floor(CONSTANTS.fontSize+15),
                fontColor = CONSTANTS.buttonFontColor,
                color = CONSTANTS.buttonColor,
                fontStyle = "bold",
                minHeight = buttonHeight,
                minWidth = 540,
              },
            },
            {
              tag = "Button",
              attributes = {
                id = "swapButton" .. self.getGUID(),
                text = "SWAP",
                onClick = "onSwap",
                fontSize = math.floor(CONSTANTS.fontSize+15),
                fontColor = CONSTANTS.buttonFontColor,
                color = CONSTANTS.buttonColor,
                fontStyle = "bold",
                minHeight = buttonHeight,
                minWidth = 540,
              },
            },           
          }       
        },
      },
    }
    
  else 
    validation = "Scripting Zones Error!"
  end

  local panelWidth = 2406
  local scale = Vector(0,0,0)
  scale.x = 0.5/1.94
  scale.z = 0.5/1.94
  -- Set table for xml UI panel
  local ui = {
    {
      tag = "Panel",
      attributes = {
        id = "MainPanel" .. self.getGUID(),
        position = "0 0 " .. -50*thickness-0.5,
        rotation = "0 0 0",
        scale = scale.x .." ".. scale.z .." 1",
        color = "#00000000",
        width = panelWidth,
        height = 744,
        allowDragging = "false",
      }, 
      children = {
        {
          tag = "Panel",
          attributes = {
            rotation = "0 0 0",
            color = CONSTANTS.bgColor,
            width = panelWidth,
            height = 530,
            allowDragging = "false",
            rectAlignment = "UpperCenter",
            childAlignment = "UpperLeft",
          }, 
          children = {
            {
              tag = "VerticalLayout",
              attributes = {
                childForceExpandHeight = "false",
                childAlignment = "UpperCenter",
                padding = "0 0 10 0",
              },
              children = {
                {
                  tag = "Text",
                  attributes = {
                    color = CONSTANTS.textFontColor,
                    fontSize = math.floor(CONSTANTS.fontSize),
                    fontStyle = "bold", 
                    text = validation,
                  },
                },
              },
            },
          },     
        },
        {
          tag = "Panel",
          attributes = {
            rotation = "0 0 0",
            color = CONSTANTS.bgColor,
            width = panelWidth,
            height = 170,
            allowDragging = "false",
            childAlignment = "LowerRight",
            childForceExpandHeight = "false",
            childForceExpandWidth = "false",
            rectAlignment = "LowerCenter",
          }, 
          children = {
            {
              tag = "Button",
              attributes = {
                id = "resetButton" .. self.getGUID(),
                text = "RESET",
                onClick = "onResetCards",
                fontSize = math.floor(CONSTANTS.fontSize),
                fontColor = CONSTANTS.buttonFontColor,
                color = CONSTANTS.buttonColor,
                fontStyle = "bold",
                rectAlignment = "Center",
                height = 100,
                width = 350,
              },
            },
          },
        },
      },
    },
  }
  if VARIABLES.validation then
    table.insert(ui[1].children[1].children[1].children,flipSection)
  end
  self.UI.setXmlTable(ui)
end

--- Manage flipping.
function onFlip(player, _, id)
  if player then recordUndo(flipLabel(id)) end
  VARIABLES.player = player
  VARIABLES.modifier = tonumber(id:match("flipButton([+-]?%d+)"..self.getGUID()))
  if VARIABLES.modifier == nil then
    VARIABLES.modifier = 0
  end

  VARIABLES.log = "flipped:"
  onDiscard()
  Wait.condition(
    function()
      VARIABLES.number = math.abs(VARIABLES.modifier) + 1
      local number = VARIABLES.number
      local flippingZone = VARIABLES.zones.flippingZone
      local conflictZone = VARIABLES.zones.conflictZone    
    
      -- Gets all objects in the deck zone. 
      local zoneOccupants = VARIABLES.zones.deckZone.getObjects()
      if zoneOccupants == nil then
        return nil
      end
    
      for i=1, #zoneOccupants, 1 do
        -- Checks if we found a deck, and get top card from it.
        if zoneOccupants[i].type == "Deck" then
          -- Checks if we got enough cards in deck.
          if #zoneOccupants[i].getObjects() >= number then
            startAction()
            VARIABLES.cardsInMotion = number
            local card
            for k=1, number, 1 do
              if number == 1 then
                position = conflictZone.getPosition()
              else
                position = VARIABLES.positionInFlippingZone
              end
              card = zoneOccupants[i].takeObject(
                {
                  position = position,
                  flip = true,
                }
              )
              addCardToLog(card)
              if k == number then
                logAction(player,nil," |")
              end
              if number == 1 then 
                stopAction()
              end

            end
            local arrivedDeck = nil
            Wait.condition(
              function()
                arrivedDeck.setLock(true)
                local arrivedDeckPosition = arrivedDeck.getPosition()
                VARIABLES.cardsInMotion = 0
                VARIABLES.cardsArrived = 0
                local cards = arrivedDeck.getObjects()
                local bj = ""
                local rj = ""
                local joker = false
                local takeTheLowest = false
                for j=1, #cards, 1 do
                  if cards[j].name == "0" then
                    bj = cards[j].guid
                    
                    joker = true
                  elseif cards[j].name == "14" then
                    rj = cards[j].guid
                    joker = true
                  end
                end  
                if bj ~= "" then
                  arrivedDeck.takeObject(
                    {
                      position = VARIABLES.zones.conflictZone.getPosition(),
                      flip = false,
                      guid = bj,
                    }
                  ) 
                elseif rj ~= "" then
                  arrivedDeck.takeObject(
                    {
                      position = VARIABLES.zones.conflictZone.getPosition(),
                      flip = false,
                      guid = rj,
                    }
                  ) 
                end
                cards = arrivedDeck.getObjects() 
                if #cards ~= 0 then
                  if VARIABLES.modifier > 0 then               
                    table.sort(cards, function (a, b) return tonumber(a.name) > tonumber(b.name) end)      
                  else
                    table.sort(cards, function (a, b) return tonumber(a.name) < tonumber(b.name) end)      
                    if cards[1].name ~= cards[2].name and not joker then
                      takeTheLowest = true 
                    end 
                  end 
                  
                  local conflictZonePosition = VARIABLES.zones.conflictZone.getPosition()
                  local cardsCount = #cards
                  local sortedCards = 0
                  for j=1, cardsCount-1, 1 do               
                    arrivedDeckPosition.y = arrivedDeckPosition.y+0.1
                    arrivedDeck.takeObject(
                      {
                        position = arrivedDeckPosition,
                        flip = false,
                        guid = cards[j].guid,
                        callback_function = function(spawned_object)
                          spawned_object.setLock(true)
                          sortedCards = sortedCards + 1
                        end,
                      }
                    )                       
                  end
                  arrivedDeckPosition.y = arrivedDeckPosition.y+0.1
                  getObjectFromGUID(cards[cardsCount].guid).setLock(true)
                  getObjectFromGUID(cards[cardsCount].guid).setPosition(arrivedDeckPosition)
                  sortedCards = sortedCards + 1
                  Wait.condition(
                    function() 
                      if takeTheLowest then
                        getObjectFromGUID(cards[1].guid).setPositionSmooth(conflictZonePosition)
                      end
                      for j=1, cardsCount, 1 do
                        getObjectFromGUID(cards[j].guid).setLock(false)
                      end
                      if takeTheLowest then 
                        cardsCount = cardsCount - 1
                      end
                      local tmpDeck = nil
                      if cardsCount ~= 1 then
                        Wait.condition(
                          function() 
                            tmpDeck.spread(CONSTANTS.spreadDistance)
                            stopAction()
                          end,
                          function()
                            local zoneOccupants = VARIABLES.zones.flippingZone.getObjects()
                            for j=1, #zoneOccupants, 1 do
                              if zoneOccupants[j].type == "Deck" then
                                if (#zoneOccupants[j].getObjects() == cardsCount) then
                                  tmpDeck = zoneOccupants[j]
                                  return true
                                end
                              end
                            end
                            return false          
                          end, 5
                        )   
                      else
                        stopAction()
                      end                     
                    end,
                    function() 
                      if sortedCards == cardsCount then
                        return true
                      else
                        return false
                      end
                    end,
                    5
                  )
                else
                  stopAction()
                end              
              end,
              function()
                local zoneOccupants = VARIABLES.zones.flippingZone.getObjects()    
                for i=1, #zoneOccupants, 1 do
                  -- Checks if we found a deck with appropriate number of cards.
                  if zoneOccupants[i].type == "Deck" then
                     if #zoneOccupants[i].getObjects() == VARIABLES.cardsInMotion then
                      arrivedDeck = zoneOccupants[i]
                      return true
                     end
                  end
                end
                return false
              end,
              5
            )            
            break
          else
            VARIABLES.log = "tried to flip with not enough cards."
            logAction(player)
            return
          end
        -- Checks if we found a single card instead.
        elseif zoneOccupants[i].type == "Card" then
          if number == 1 then
            startAction()
            VARIABLES.cardsInMotion = 1
            addCardToLog(zoneOccupants[i])
            zoneOccupants[i].setPositionSmooth(conflictZone.getPosition())
            local rotation = zoneOccupants[i].getRotation()
            rotation.z = 0
            zoneOccupants[i].setRotationSmooth(rotation)
            logAction(player)
            stopAction()
            break
          else
            VARIABLES.log = "tried to flip with not enough cards."
            logAction(player)
          end
        end
      end
    end,
    function()
      local conflictOccupants = VARIABLES.zones.conflictZone.getObjects()
      local flippingOccupants = VARIABLES.zones.flippingZone.getObjects()

      for i=1, #conflictOccupants, 1 do
        -- Checks if we found a deck, and get top card from it.
        if conflictOccupants[i].type == "Deck"  or conflictOccupants[i].type == "Card" then
          return false
        end
      end

      for i=1, #flippingOccupants, 1 do
        -- Checks if we found a deck, and get top card from it.
        if flippingOccupants[i].type == "Deck"  or flippingOccupants[i].type == "Card" then
          return false
        end
      end
      return true
    end
  )
end

--- Discard cards from the conflict and the flip zone.
function onDiscard(player, _, _)
  if player then recordUndo("Discard") end
  startAction()
  VARIABLES.finishedDiscard = false
  local discardPosition = VARIABLES.zones.discardZone.getPosition()
  local discardOccupants = VARIABLES.zones.discardZone.getObjects()
  local conflictOccupants = VARIABLES.zones.conflictZone.getObjects()
  local flippingOccupants = VARIABLES.zones.flippingZone.getObjects()
  local empowermentOccupants = VARIABLES.zones.empowermentZone.getObjects()
  local cardsCount = 0
  local cardUsedInDuelGUID = ""

  for i=1, #discardOccupants, 1 do
    -- Checks if we found a deck or a card
    if discardOccupants[i].type == "Deck" then
      cardsCount = cardsCount + #discardOccupants[i].getObjects()
    end

    if discardOccupants[i].type == "Card" then
      cardsCount = cardsCount + 1
    end
  end

  for i=1, #empowermentOccupants, 1 do
    -- Checks if we found a deck or a card
    if empowermentOccupants[i].type == "Deck" then
      cardsCount = cardsCount + #empowermentOccupants[i].getObjects()
      local rotation = empowermentOccupants[i].getRotation()
      rotation.z = 0
      empowermentOccupants[i].setLock(true)
      empowermentOccupants[i].setRotation(rotation)
      empowermentOccupants[i].setPosition(discardPosition)
    end

    if empowermentOccupants[i].type == "Card" then
      cardsCount = cardsCount + 1
      local rotation = empowermentOccupants[i].getRotation()
      rotation.z = 0
      empowermentOccupants[i].setLock(true)
      empowermentOccupants[i].setRotation(rotation)
      empowermentOccupants[i].setPosition(discardPosition)
    end
  end 

  discardPosition.y = discardPosition.y + 0.5
  for i=1, #conflictOccupants, 1 do
    -- Checks if we found a deck or a card
    if conflictOccupants[i].type == "Deck" then
      local cards = conflictOccupants[i].getObjects()
      local position = discardPosition

      cardsCount = cardsCount + #cards
      cardUsedInDuelGUID = cards[#cards].guid

      for j=1, #cards, 1 do
        conflictOccupants[i].takeObject(
          {
            position = discardPosition,
            top = false,
            smooth = false,
            callback_function = function(spawned_object)
              spawned_object.setLock(true)
              local rotation = spawned_object.getRotation()
              rotation.z = 0
              spawned_object.setRotation(rotation)               
            end,
          }
        )
        discardPosition.y = discardPosition.y + 0.1        
      end
      break
    elseif conflictOccupants[i].type == "Card" then
      cardUsedInDuelGUID = conflictOccupants[i].getGUID() 
      cardsCount = cardsCount + 1
      local rotation = conflictOccupants[i].getRotation()
      rotation.z = 0
      conflictOccupants[i].setLock(true)
      conflictOccupants[i].setRotation(rotation) 
      conflictOccupants[i].setPosition(discardPosition) 
      discardPosition.y = discardPosition.y + 0.1   
    end
  end
  discardPosition.y = discardPosition.y + 0.5
  for i=1, #flippingOccupants, 1 do
    -- Checks if we found a deck or a card
    if flippingOccupants[i].type == "Deck" then
      cardsCount = cardsCount + #flippingOccupants[i].getObjects()
      local rotation = flippingOccupants[i].getRotation()
      rotation.z = 0
      flippingOccupants[i].setLock(true)
      flippingOccupants[i].setRotation(rotation)
      flippingOccupants[i].setPosition(discardPosition)
    end

    if flippingOccupants[i].type == "Card" then
      cardsCount = cardsCount + 1
      local rotation = flippingOccupants[i].getRotation()
      rotation.z = 0
      flippingOccupants[i].setLock(true)
      flippingOccupants[i].setRotation(rotation)
      flippingOccupants[i].setPosition(discardPosition)
    end
  end

  discardPosition.y = discardPosition.y + 0.5
  cardUsedInDuel = getObjectFromGUID(cardUsedInDuelGUID)
  if cardUsedInDuel ~= nil then
    local rotation = cardUsedInDuel.getRotation()
    rotation.z = 0
    cardUsedInDuel.setLock(true)
    cardUsedInDuel.setRotation(rotation)
    cardUsedInDuel.setPosition(discardPosition)
  end
  if cardsCount ~= 0 then
    Wait.condition(
      function()
        local discardOccupants = VARIABLES.zones.discardZone.getObjects()
        for i=1, #discardOccupants, 1 do
          if discardOccupants[i].type == "Deck" or discardOccupants[i].type == "Card" then
            discardOccupants[i].setLock(false) 
          end  
        end 
        Wait.condition(
          function()
            VARIABLES.finishedDiscard = true
            stopAction()
          end,
          function()
            local discardOccupants = VARIABLES.zones.discardZone.getObjects()
            for i=1, #discardOccupants, 1 do
              if discardOccupants[i].type == "Deck" then
                if cardsCount == #discardOccupants[i].getObjects() then
                  return true
                else
                  return false
                end
              elseif discardOccupants[i].type == "Card" then
                if cardsCount == 1 then
                  return true
                else
                  return false
                end  
              end
            end 
            return false           
          end,
          5,function()
            VARIABLES.finishedDiscard = true
            stopAction()
          end
        )
      end,
      function()
        local discardOccupants = VARIABLES.zones.discardZone.getObjects()
        local cardsInDiscard = 0
        for i=1, #discardOccupants, 1 do
          if discardOccupants[i].type == "Deck" then
            
            cardsInDiscard = cardsInDiscard + #discardOccupants[i].getObjects()
            if cardsCount == cardsInDiscard then
              return true
            end
          end
          if discardOccupants[i].type == "Card" then
            cardsInDiscard = cardsInDiscard + 1
            if cardsCount == cardsInDiscard then
              return true
            end
          end
        end
        return false      
      end,
      5,
      function()
        VARIABLES.finishedDiscard = true
        stopAction()
      end
    )
  else 
    VARIABLES.finishedDiscard = true
    stopAction()
  end

end

--- Transfer cards from discard to deck and shuffles them. 
function onReshuffle(player, _, _)
  if player then recordUndo("Reshuffle") end
  startAction()
  VARIABLES.log = "performed: Reshuffle"
  VARIABLES.finishedReshuffle = false
  local discardOccupants = VARIABLES.zones.discardZone.getObjects()
  local deckOccupants = VARIABLES.zones.deckZone.getObjects()
  local deckPosition = VARIABLES.zones.deckZone.getPosition() 
  local cardsCount = 0

  for i=1, #discardOccupants, 1 do
    -- Checks if we found a deck or a card
    if discardOccupants[i].type == "Deck" or discardOccupants[i].type == "Card" then
      if discardOccupants[i].type == "Deck" then
        cardsCount = cardsCount + #discardOccupants[i].getObjects()
      else
        cardsCount = cardsCount + 1
      end
      local rotation = discardOccupants[i].getRotation()
      rotation.z = 180
      discardOccupants[i].setRotation(rotation)
      discardOccupants[i].setPosition(deckPosition)
      discardOccupant = discardOccupants[i]
      break
    end
  end 

  for i=1, #deckOccupants, 1 do
    -- Checks if we found a deck or a card
    if deckOccupants[i].type == "Deck" or deckOccupants[i].type == "Card" then
      if deckOccupants[i].type == "Deck" then
        cardsCount = cardsCount + #deckOccupants[i].getObjects()
      else
        cardsCount = cardsCount + 1
      end
      break
    end
  end 

  Wait.condition(
    function()
      local deckOccupants = VARIABLES.zones.deckZone.getObjects()
      for i=1, #deckOccupants, 1 do
        -- Checks if we found a deck
        if deckOccupants[i].type == "Deck" then
          deckOccupants[i].randomize()
        end
      end
      VARIABLES.finishedReshuffle = true
      logAction(player)
      stopAction()
    end,
    function()
      if cardsCount == 0 then
        return true
      else
        local deckOccupants = VARIABLES.zones.deckZone.getObjects()
        for i=1, #deckOccupants, 1 do
          -- Checks if we found a deck or a card
          if deckOccupants[i].type == "Deck" then
            if cardsCount == #deckOccupants[i].getObjects() then              
              return true
            end 
          elseif deckOccupants[i].type == "Card" then
            if cardsCount == 1 then              
              return true
            end
          end
        end
        return false 
      end
      return false
    end,
    5,
    function()
      VARIABLES.finishedReshuffle = true
      logAction(player,nil," wrong")
      stopAction()
    end
  ) 
end

--- Swaps cards between deck and discard.
function onSwap(player, _, _)
  if player then recordUndo("Swap") end
  startAction()
  VARIABLES.log = "performed: Swap Deck with Discard"
  local discardOccupants = VARIABLES.zones.discardZone.getObjects()
  local discardPosition = VARIABLES.zones.discardZone.getPosition()
  local deckOccupants = VARIABLES.zones.deckZone.getObjects()
  local deckPosition = VARIABLES.zones.deckZone.getPosition()
  local discardOccupant = nil
  local deckOccupant = nil

  for i=1, #discardOccupants, 1 do
    -- Checks if we found a deck or a card
    if discardOccupants[i].type == "Deck" or discardOccupants[i].type == "Card" then
      discardOccupants[i].setLock(true)
      local rotation = discardOccupants[i].getRotation()
      rotation.z = 180
      discardOccupants[i].setRotationSmooth(rotation)
      discardOccupants[i].setPositionSmooth(deckPosition)
      discardOccupant = discardOccupants[i]     
      break
    end
  end  

  for i=1, #deckOccupants, 1 do
    -- Checks if we found a deck or a card
    if deckOccupants[i].type == "Deck" or deckOccupants[i].type == "Card" then
      deckOccupants[i].setLock(true)
      local rotation = deckOccupants[i].getRotation()
      rotation.z = 0
      deckOccupants[i].setRotationSmooth(rotation)
      deckOccupants[i].setPositionSmooth(discardPosition)
      deckOccupant = deckOccupants[i]
      break
    end
  end 
  
  Wait.condition(
    function()
      if discardOccupant then
        discardOccupant.setLock(false)
      end
      if deckOccupant then
        deckOccupant.setLock(false)
      end
      logAction(player)
      stopAction()
    end,
    function()
      local condition = true
      if discardOccupant ~= nil then
        condition = condition and discardOccupant.resting
      end
      if deckOccupant ~= nil then
        condition = condition and deckOccupant.resting
      end
      return condition
    end,
    5,
    function()
      logAction(player)
      stopAction()
    end
  )  

end

--- Transfer cards from discard to deck and shuffles them. 
function onRemoved(player, _, _)
  startAction()
  VARIABLES.finishedRemoved = false
  local removedOccupants = VARIABLES.zones.removedZone.getObjects()
  local deckOccupants = VARIABLES.zones.deckZone.getObjects()
  local deckPosition = VARIABLES.zones.deckZone.getPosition()
  local cardsCount = 0

  local player = getPlayer(VARIABLES.playerColor)
  if player then 
    local handOccupants = player.getHandObjects()

    for i=1, #handOccupants, 1 do
        cardsCount = cardsCount + 1
        local rotation = handOccupants[i].getRotation()
        rotation.z = 180
        handOccupants[i].setPosition(deckPosition)
        handOccupants[i].setRotation(rotation)      
    end  
  end

  for i=1, #removedOccupants, 1 do
    -- Checks if we found a deck or a card
    if removedOccupants[i].type == "Deck" or removedOccupants[i].type == "Card" then
      if removedOccupants[i].type == "Deck" then
        cardsCount = cardsCount + #removedOccupants[i].getObjects()
      else
        cardsCount = cardsCount + 1
      end
      local rotation = removedOccupants[i].getRotation()
      rotation.z = 180
      removedOccupants[i].setRotation(rotation)
      removedOccupants[i].setPosition(deckPosition)
      break
    end
  end

  if cardsCount ~= 0 then
    for i=1, #deckOccupants, 1 do
      -- Checks if we found a deck or a card
      if deckOccupants[i].type == "Deck" or deckOccupants[i].type == "Card" then
        if deckOccupants[i].type == "Deck" then
          cardsCount = cardsCount + #deckOccupants[i].getObjects()
        else
          cardsCount = cardsCount + 1
        end
        break
      end
    end

    Wait.condition(
      function()
        VARIABLES.finishedRemoved = true
        stopAction()
      end,
      function()
        local deckOccupants = VARIABLES.zones.deckZone.getObjects()
        for i=1, #deckOccupants, 1 do
          -- Checks if we found a deck or a card
          if deckOccupants[i].type == "Deck" then
            if cardsCount == #deckOccupants[i].getObjects() then              
              return true
            end 
          elseif deckOccupants[i].type == "Card" then
            if cardsCount == 1 then              
              return true
            end
          end
        end
        return false          
      end,
      5,
      function()
        VARIABLES.finishedRemoved = true
        stopAction()
      end
    ) 
  else
    VARIABLES.finishedRemoved = true
    stopAction()
  end  
end

--- Gather all the cards in the deck zone and shuffles them.
function onResetCards(player, _, _)
  if player then recordUndo("Reset") end
  startAction()
  VARIABLES.stopLogging = true
  onDiscard()
  Wait.condition(
    function()
      onRemoved()
      Wait.condition(
        function()
          onReshuffle()
          Wait.condition(
            function()
              VARIABLES.log = "performed: Reset Deck"
              VARIABLES.stopLogging = false
              logAction(player)
              stopAction()        
            end,
            function()              
              return VARIABLES.finishedReshuffle
            end,
            5,
            function()
              VARIABLES.log = "performed: Reset Deck"
              VARIABLES.stopLogging = false
              logAction(player)
              stopAction()        
            end
          )                    
        end,
        function()
          return VARIABLES.finishedRemoved
        end,
        5,
        function()
          stopAction()        
        end
      )      
    end,
    function()
      return VARIABLES.finishedDiscard
    end,
    5,
    function()
      stopAction()        
    end
  )
end

--- Every button that is greyed out while an action runs, and the function it calls.
-- The ids get this panel's GUID appended (e.g. "flipButton-3d224ab").
ACTION_BUTTONS = {
  { id = "resetButton",     fn = "onResetCards" },
  { id = "flipButton-3",    fn = "onFlip" },
  { id = "flipButton-2",    fn = "onFlip" },
  { id = "flipButton-1",    fn = "onFlip" },
  { id = "flipButton0",     fn = "onFlip" },
  { id = "flipButton1",     fn = "onFlip" },
  { id = "flipButton2",     fn = "onFlip" },
  { id = "flipButton3",     fn = "onFlip" },
  { id = "discardButton",   fn = "onDiscard" },
  { id = "reshuffleButton", fn = "onReshuffle" },
  { id = "swapButton",      fn = "onSwap" },
  { id = "undoButton",      fn = "onUndo" },
}
DISABLED_BUTTON_COLOR = "#555555"

--- Greys out (enabled = false) or restores (enabled = true) every action button,
-- both on the panel itself (self.UI) and on its floating screen copy (UI, the
-- Global UI defined in Global.xml). The floating buttons use the same ids, and
-- call this object's functions as "<guid>/<function>".
function setActionButtonsEnabled(enabled)
  local guid = self.getGUID()
  local color = enabled and CONSTANTS.buttonColor or DISABLED_BUTTON_COLOR
  for _, button in ipairs(ACTION_BUTTONS) do
    local id = button.id .. guid
    self.UI.setAttribute(id, "color", color)
    self.UI.setAttribute(id, "onClick", enabled and button.fn or "")
    UI.setAttribute(id, "color", color)
    UI.setAttribute(id, "onClick", enabled and (guid .. "/" .. button.fn) or "")
  end
end

function startAction()
  setActionButtonsEnabled(false)
end

function stopAction()
  setActionButtonsEnabled(true)
  UNDO.lastActionTime = Time.time
end

function logAction(player, prefix, suffix)
  if not VARIABLES.stopLogging then
    if prefix then
      VARIABLES.log = prefix .. VARIABLES.log
    end

    if suffix then
      VARIABLES.log = VARIABLES.log .. suffix
    end 

    local color = Color.white
    local name = "Unknown"
    if player then
      name = player.steam_name 
      color = player.color 
    end

    VARIABLES.log = name .. " " .. VARIABLES.log

    printToAll(VARIABLES.log, color)
    VARIABLES.log = ""
  end
end

function addCardToLog(card)
  local name = card.getName() 
  local description = card.getDescription() 

  if name == "0" or name == "14" then
    VARIABLES.log = VARIABLES.log .. " | " .. description 
  else
    VARIABLES.log = VARIABLES.log .. " | " .. name .. " of " .. description .. "s"
  end            
end

function onObjectEnterScriptingZone(zone, object)
  if UNDO.restoring then
    return -- cards being put back by UNDO: don't log them as duel cards
  end
  if object.type == "Card" then
    local objectGUID = object.getGUID()
    local objectCopy = object
    if zone == VARIABLES.zones.empowermentZone then
      local player = getPlayer(object.held_by_color)      
      if player == nil then
        player = VARIABLES.player
      end
      if VARIABLES.visitingEmpowermentZone == nil then
        VARIABLES.visitingEmpowermentZone = object
        local handSnapshot = snapshotIfFromHand(object, "Empower from hand")

        Wait.condition(
          function()
            Wait.time(
              function()
                local cardStayed = false
                local card
                local zoneOccupants = zone.getObjects()
                for i=1, #zoneOccupants, 1 do
                  -- Checks if we found a deck or a card
                  if zoneOccupants[i].type == "Deck" then
                    local deckOccupants = zoneOccupants[i].getObjects()
                    for j=1, #deckOccupants, 1 do
                      if deckOccupants[j].guid == objectGUID then
                        cardStayed = true
                        break
                      end
                    end
                  elseif zoneOccupants[i].type == "Card" then
                    if zoneOccupants[i] == object then              
                      cardStayed = true
                      break
                    end
                  end
                end
                if cardStayed then
                  if handSnapshot then pushUndo(handSnapshot) end
                  local value = tonumber(object.getName())
                  if value ~= 0 and value <= 5 then
                    addCardToLog(objectCopy)
                    logAction(player,"empowered a duel with a", " |") 
                  else
                    logAction(player,"empowered a duel with an illegal card!")
                  end
                end
                VARIABLES.visitingEmpowermentZone = nil
              end,
              0.1
            ) 
          end,
          function()
            return object.isDestroyed() or object.resting
          end,
          5
        )
      end        
    end
    
    if zone == VARIABLES.zones.conflictZone then
      local player = getPlayer(object.held_by_color)      
      if player == nil then
        player = VARIABLES.player
      end
      if VARIABLES.visitingDuelZone == nil then
        VARIABLES.visitingDuelZone = object
        local handSnapshot = snapshotIfFromHand(object, "Cheat from hand")
        Wait.condition(
          function()
            Wait.time(
              function()
                local cardStayed = false
                local zoneOccupants = zone.getObjects()
                for i=1, #zoneOccupants, 1 do
                  -- Checks if we found a deck or a card
                  if zoneOccupants[i].type == "Deck" then
                    local deckOccupants = zoneOccupants[i].getObjects()
                    for j=1, #deckOccupants, 1 do
                      if deckOccupants[j].guid == objectGUID then
                        cardStayed = true
                        break
                      end
                    end
                  elseif zoneOccupants[i].type == "Card" then
                    if zoneOccupants[i] == object then              
                      cardStayed = true
                      break
                    end
                  end
                end

                if cardStayed then
                  if handSnapshot then pushUndo(handSnapshot) end
                  local zoneOccupants = zone.getObjects()
                  for i=1, #zoneOccupants, 1 do
                    -- Checks if we found a deck or a card
                    if zoneOccupants[i].type == "Deck" or (zoneOccupants[i].type == "Card" and zoneOccupants[i] ~= object) then
                      addCardToLog(objectCopy)
                      logAction(player,"cheated fate with a", " |")
                      return true          
                    end
                  end
                  addCardToLog(objectCopy)
                  logAction(player,"chose a", " | for a duel")              
                end
                VARIABLES.visitingDuelZone = nil 
              end,
              0.1
            ) 
          end,
          function()
            return object.isDestroyed() or object.resting
          end,
          5
        ) 
      end              
    end
      
  end
end

---------------------------------------------------------------------------
-- UNDO
-- Before every button action (and when a card is cheated or used to empower
-- from the hand) the panel takes a snapshot of where all of this player's
-- fate cards are: every deck and loose card on the table, with its exact
-- position and card order (getData), plus the fate cards in the hand.
-- UNDO destroys those cards as they are now and spawns the snapshot back
-- (spawnObjectData). Up to UNDO_LIMIT snapshots are kept; they are not saved
-- with the game.
--
-- Which cards are "this player's": NOT by GUID. The Red and Blue fate decks
-- were copied from each other, so their cards share GUIDs, and TTS gives a
-- card a new GUID when it comes out of a deck while its GUID is taken. Each
-- card is instead labelled in its GM Notes ("M4E fate deck: Red"), which
-- stays with the card in and out of decks.
---------------------------------------------------------------------------
UNDO_LIMIT = 10           -- how many actions can be undone
HAND_POLL_INTERVAL = 0.3  -- seconds between hand checks (to notice a card leaving the hand)
FROM_HAND_WINDOW = 60     -- a card that left the hand this many seconds ago still counts as "from the hand"
RESTORE_SETTLE_TIME = 1.5 -- seconds after an undo before buttons and zone logging come back
LABEL_DELAY = 2           -- seconds after loading before cards are labelled (zones need a moment to fill)

UNDO = {
  history = {},       -- snapshots, oldest first
  label = "",         -- GM Notes text marking this panel's cards, set in Undo_Init
  handSeen = {},      -- guid -> true: cards in the hand at the last check
  leftHandAt = {},    -- guid -> Time.time when the card was first seen missing from the hand
  lastActionTime = 0, -- Time.time when the last button action finished
  restoring = false,  -- true while an undo (or the first labelling) is respawning cards
}

--- Starts undo tracking. Called from onLoad once the zones are valid.
function Undo_Init()
  UNDO.label = "M4E fate deck: " .. VARIABLES.playerColor
  pollHand()
  Wait.time(pollHand, HAND_POLL_INTERVAL, -1)
  Wait.time(labelOwnCards, LABEL_DELAY)
end

--- Is this card (an object, or an entry from deck.getObjects()) labelled as ours?
function isOurLabel(notes)
  return notes == UNDO.label
end

--- Is this GM Notes text empty (an unlabelled card)?
function isUnlabelled(notes)
  return notes == nil or notes == ""
end

--- The cards (guid -> object) in this panel's player's hand.
function handCards()
  local cards = {}
  local ok, objects = pcall(function()
    return Player[VARIABLES.playerColor].getHandObjects()
  end)
  if ok and objects then
    for _, obj in ipairs(objects) do
      if obj.type == "Card" then
        cards[obj.getGUID()] = obj
      end
    end
  end
  return cards
end

--- Notes which cards have left the hand since the last check, and when.
-- (GUIDs are fine here: a loose object keeps its GUID while it stays loose.)
function pollHand()
  local now = handCards()
  for guid in pairs(UNDO.handSeen) do
    if not now[guid] and not UNDO.leftHandAt[guid] then
      UNDO.leftHandAt[guid] = Time.time
    end
  end
  UNDO.handSeen = {}
  for guid in pairs(now) do
    UNDO.handSeen[guid] = true
    UNDO.leftHandAt[guid] = nil
  end
end

--- Labels unlabelled loose cards in this panel's zones, and fate cards (number
-- names) in the hand. Cards already labelled for the other colour are left alone.
function labelLooseCards()
  for _, zone in pairs(VARIABLES.zones) do
    for _, obj in ipairs(zone.getObjects()) do
      if obj.type == "Card" and isUnlabelled(obj.getGMNotes()) then
        obj.setGMNotes(UNDO.label)
      end
    end
  end
  for _, obj in pairs(handCards()) do
    if tonumber(obj.getName()) ~= nil and isUnlabelled(obj.getGMNotes()) then
      obj.setGMNotes(UNDO.label)
    end
  end
end

--- Labels every unlabelled card inside deck data (the data of a Deck object).
-- Returns true if anything changed.
function labelDeckData(data)
  local changed = false
  for _, card in ipairs(data.ContainedObjects or {}) do
    if isUnlabelled(card.GMNotes) then
      card.GMNotes = UNDO.label
      changed = true
    end
  end
  return changed
end

--- Runs once after loading: labels this panel's cards. Cards inside a deck can
-- only be changed through the deck's data, so a deck with unlabelled cards is
-- respawned from its labelled data (same place, same order). After the first
-- load of a save this finds nothing to do.
function labelOwnCards()
  labelLooseCards()
  local seen = {}
  for _, zone in pairs(VARIABLES.zones) do
    for _, obj in ipairs(zone.getObjects()) do
      local guid = obj.getGUID()
      if obj.type == "Deck" and not seen[guid] then
        seen[guid] = true
        local data = obj.getData()
        if labelDeckData(data) then
          UNDO.restoring = true
          obj.destruct()
          Wait.frames(function()
            spawnObjectData({ data = data })
            Wait.time(function() UNDO.restoring = false end, RESTORE_SETTLE_TIME)
          end, 2)
        end
      end
    end
  end
end

--- Does this deck hold our cards, and does it hold anyone else's?
-- Unlabelled cards in a deck with ours count as ours (they get labelled).
function deckOwnership(deck)
  local ours, others, unlabelled = false, false, false
  for _, card in ipairs(deck.getObjects()) do
    if isOurLabel(card.gm_notes) then
      ours = true
    elseif isUnlabelled(card.gm_notes) then
      unlabelled = true
    else
      others = true
    end
  end
  return ours, others, unlabelled
end

--- Records where all of this panel's cards are right now.
-- heldCard (optional): a card that has just come out of the hand; it is
-- recorded as being in the hand.
-- Returns { label, piles = {data...}, hand = {data...} }.
function takeSnapshot(label, heldCard)
  labelLooseCards()
  local snapshot = { label = label, piles = {}, hand = {} }
  local inHand = handCards()
  local heldGuid = heldCard and heldCard.getGUID()

  for _, obj in ipairs(getObjects()) do
    local guid = obj.getGUID()
    if obj.type == "Card" and guid ~= heldGuid and isOurLabel(obj.getGMNotes()) then
      if inHand[guid] then
        table.insert(snapshot.hand, obj.getData())
      else
        table.insert(snapshot.piles, obj.getData())
      end
    elseif obj.type == "Deck" then
      local ours = deckOwnership(obj)
      if ours then
        local data = obj.getData()
        labelDeckData(data) -- any unlabelled cards come back labelled
        table.insert(snapshot.piles, data)
      end
    end
  end

  if heldCard then
    heldCard.setGMNotes(UNDO.label)
    table.insert(snapshot.hand, heldCard.getData())
  end
  return snapshot
end

--- Adds a snapshot to the history, dropping the oldest past UNDO_LIMIT.
function pushUndo(snapshot)
  table.insert(UNDO.history, snapshot)
  while #UNDO.history > UNDO_LIMIT do
    table.remove(UNDO.history, 1)
  end
end

--- Called at the start of every button action that was clicked by a player.
function recordUndo(label)
  if UNDO.restoring or not VARIABLES.validation then
    return
  end
  pushUndo(takeSnapshot(label))
end

--- If card has just come out of this player's hand, returns a snapshot of the
-- table as it was before (card back in the hand); otherwise nil.
function snapshotIfFromHand(card, label)
  if UNDO.restoring or not VARIABLES.validation then
    return nil
  end
  local guid = card.getGUID()
  local leftAt = UNDO.leftHandAt[guid]
  if leftAt == nil
      or Time.time - leftAt > FROM_HAND_WINDOW
      or leftAt < UNDO.lastActionTime then -- moved out of the hand by a button (e.g. RESET)
    return nil
  end
  local notes = card.getGMNotes()
  if not (isOurLabel(notes) or isUnlabelled(notes)) then
    return nil -- the other player's card
  end
  UNDO.leftHandAt[guid] = nil
  return takeSnapshot(label, card)
end

--- Readable label for a flip button id, e.g. "Flip ++".
function flipLabel(id)
  -- The GUID is part of the pattern because Blue's (9332c8) starts with digits.
  local modifier = tonumber((id or ""):match("flipButton([+-]?%d+)" .. self.getGUID())) or 0
  if modifier == 0 then
    return "Flip"
  end
  local sign = modifier > 0 and "+" or "-"
  return "Flip " .. string.rep(sign, math.abs(modifier))
end

--- Spawns a card from its data into this panel's player's hand.
function spawnIntoHand(data, index)
  local ok, hand = pcall(function()
    return Player[VARIABLES.playerColor].getHandTransform()
  end)
  if ok and hand then
    data.Transform.posX = hand.position.x
    data.Transform.posY = hand.position.y + 0.5 + index * 0.1
    data.Transform.posZ = hand.position.z
    data.Transform.rotX = 0
    data.Transform.rotY = hand.rotation.y + 180
    data.Transform.rotZ = 0
  end
  data.Locked = false
  spawnObjectData({ data = data })
end

--- UNDO button: puts this panel's cards back where they were before the last action.
function onUndo(player, _, _)
  if UNDO.restoring then
    return
  end
  local snapshot = table.remove(UNDO.history)
  if snapshot == nil then
    if player then
      printToColor("Nothing to undo on the " .. VARIABLES.playerColor .. " flip panel.", player.color, Color.white)
    end
    return
  end

  -- Find every object holding our cards now: loose cards (table or hand) and decks.
  local toDestroy = {}
  for _, obj in ipairs(getObjects()) do
    if obj.type == "Card" and isOurLabel(obj.getGMNotes()) then
      table.insert(toDestroy, obj)
    elseif obj.type == "Deck" then
      local ours, others = deckOwnership(obj)
      if ours and others then
        -- A deck mixes our cards with the other player's: rebuilding it would
        -- delete or duplicate cards, so stop and change nothing.
        table.insert(UNDO.history, snapshot)
        if player then
          printToColor("Can't undo: a deck near " .. tostring(obj.getPosition()) ..
            " mixes Red and Blue fate cards. Separate them first.", player.color, Color.white)
        end
        return
      end
      if ours then
        table.insert(toDestroy, obj)
      end
    end
  end

  UNDO.restoring = true
  startAction()
  for _, obj in ipairs(toDestroy) do
    obj.destruct()
  end

  -- Wait two frames so the old objects are really gone before spawning.
  Wait.frames(function()
    for _, data in ipairs(snapshot.piles) do
      spawnObjectData({ data = data })
    end
    for index, data in ipairs(snapshot.hand) do
      spawnIntoHand(data, index)
    end
    Wait.time(function()
      UNDO.leftHandAt = {}
      pollHand()
      UNDO.restoring = false
      stopAction()
      VARIABLES.log = "undid: " .. snapshot.label .. " (" .. #UNDO.history .. " more undo(s) left)"
      logAction(player)
    end, RESTORE_SETTLE_TIME)
  end, 2)
end

--- Gets player by color.
function getPlayer(color)
  for _, player in ipairs(Player.getPlayers()) do
    if player.color == color then
      return player
    end
  end
  return nil
end

--- Print table (dev)
function printTable(obj,option)
  if type(obj) ~= 'table' then return obj end
  local res = {}
  for k, v in pairs(obj) do
    if option == "s" then
      print(k..": ",v)
    else
      print(k..": ",printTable(v))
    end
  end
  print("--")
  return res
end