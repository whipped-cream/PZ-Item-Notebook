-- UI
require "ItemNotebookUI"


---@param item InventoryItem
---@param menu ISContextMenu
local function handleItemNotebookConversions(item, menu)
    if item.canBeWrite and item:canBeWrite() then
        if not item:getModData().ItemNotebook then 
            -- Item is a valid candidate for an item notebook
            local function convertToItemNotebook() 
                print(string.format("Item designated as Item Notebook with name %s", item:getName()))

                local data = item:getModData()
                data.ItemNotebook = data.ItemNotebook or {}

                data.ItemNotebook.version = 1

                data.ItemNotebook.locations = {}

                item:setName("Item Notebook")
            end

            menu:addOption("Designate as item notebook", item, convertToItemNotebook)
        else
            -- Item is already an item notebook. 
            -- Add an option to convert it back
            local function convertToStandardNotebook()
                local data = item:getModData()
                data.ItemNotebook = nil
                local scriptItem = item:getScriptItem()
                if scriptItem then
                    item:setName(scriptItem:getDisplayName())
                end
            end
            -- Add an option to print all locations to the console
            local function printItemNotebookDebug()
                local data = item:getModData()
                for _, location in ipairs(data.ItemNotebook.locations) do
                    for _, item in ipairs(location.details) do
                        print(item.name)                            
                        print(item.count)
                    end
                    print(location.pos.name)
                    print(location.pos.x)
                    print(location.pos.y)
                    print(location.pos.z)
                end
            end

            -- Add an option to show the item notebook UI
            local function openItemNotebookUI()
                local w = getCore():getScreenWidth() / 5.;
                local h = getCore():getScreenHeight() / 5.;
                local x = getMouseX();
                local y = getMouseY();
                local itemNotebookUI = ItemNotebookUI:new(x, y, w, h, item, eraseEntry);
                itemNotebookUI:initialise();
                itemNotebookUI:addToUIManager();
            end

            menu:addOption("Convert to normal notebook", item, convertToStandardNotebook)
            menu:addOption("View entries", item, openItemNotebookUI)
            menu:addOption("Debug print", item, printItemNotebookDebug)
        end
    end
end


---@param item InventoryItem
local function getItemLocation(item)
    -- Items can be stored on the ground or in nested containers
    local container = item:getOutermostContainer()
    
    if container then
        -- Non furniture containers have worlditems
        local worldItem = container:getWorldItem() 
        if worldItem then
            local gridSquare = worldItem:getSquare()
            return {
                name = gridSquare:getRoom():getName(),
                x = worldItem:getWorldPosX(),
                y = worldItem:getWorldPosY(),
                z = worldItem:getWorldPosZ(),
            }
        else
            -- Furniture containers have this position
            if container.getSourceGrid then
                local gridSquare = container:getSourceGrid()
                return {
                    name = gridSquare:getRoom():getName(),
                    x = gridSquare:getX(),
                    y = gridSquare:getY(),
                    z = gridSquare:getZ(),
                }
            end
        end
    else
        -- Item is on the ground
        local worldItem = item:getWorldItem()
        local gridSquare = worldItem:getSquare()
        return {
            name = gridSquare:getRoom():getName(),
            x = worldItem:getWorldPosX(),
            y = worldItem:getWorldPosY(),
            z = worldItem:getWorldPosZ(),
        }
    end
end


---@param playerNum int
---@param menu ISContextMenu
---@param items InventoryItem[]
local function OnFillInventoryObjectContextMenu(playerNum, menu, items)    
    if not playerNum or not menu or not items then return end

    if #items == 1 then
        local item
        -- A stack with single item is selected. Count is 2 for unknwown reasons
        if items[1]["count"] == 2 then  
            item = items[1]["items"][1]
        else
            item = items[1]
        end
            
        if item then 
            handleItemNotebookConversions(item, menu)
        end
    end

    -- For marking as item notebook we specifically want one item, no stacks
    -- For writing down locations we shouldn't care too much
    -- Grab a test item to get data out of
    local testItem
    if items[1]["items"] then
        testItem = items[1]["items"][1]
    else
        testItem = items[1]
    end    

    -- If item is not currently in users inventory then add an option to record its location in an item notebook if one is available
    if not testItem:isInPlayerInventory() then
        -- If we have an item notebook, a pen/pencil, and a compass in our inventory
        local player = getSpecificPlayer(playerNum)
        local inventory = player:getInventory()
        local pen = inventory:getFirstTagRecurse(ItemTag.WRITE)
        if pen and inventory:containsTagRecurse(ItemTag.COMPASS) then
            -- This could be slow-ish so gate it behind the above if
            local itemNotebook = inventory:getFirstEvalRecurse(function(item)
                local data = item:getModData()
                return data and data.ItemNotebook ~= nil
            end)
            if itemNotebook then
                local function addToItemNotebook() 
                    local itemsTest = items

                    print("Added to item notebook!")
                    local data = itemNotebook:getModData()
                    data.ItemNotebook.locations = data.ItemNotebook.locations or {}

                    local details = {}

                    for _, selected in ipairs(items) do
                        if selected.items then
                            local item = selected.items[1]

                            if item then
                                local tex = item:getTex()
                                table.insert(details, {
                                    name = item:getName(),
                                    fullType = item:getFullType(),
                                    count = selected.count - 1,
                                    iconName = tex and tex:getName() or nil,
                                })
                            end
                        else
                            local tex = selected:getTex()
                            table.insert(details, {
                                name = selected:getName(),
                                fullType = selected:getFullType(),
                                count = 1,
                                iconName = tex and tex:getName() or nil,
                            })
                        end
                    end
                    local entry = {
                        details = details,
                        pos = getItemLocation(testItem)
                    }

                    table.insert(data.ItemNotebook.locations, entry)
                end

                menu:addOption("Record location in Item Notebook", items, addToItemNotebook)
            end
        end 
    end
end


function eraseEntry(notebook, entry)
    if not notebook or not entry then return end

    local data = notebook:getModData()
    local notebookData = data.ItemNotebook
    if not notebookData or not notebookData.locations then return end

    for locIndex, location in ipairs(notebookData.locations) do
        if location == entry.location then
            for detIndex, detail in ipairs(location.details or {}) do
                if detail == entry.detail then
                    table.remove(location.details, detIndex)
                    break
                end
            end
            -- clean up the whole location if it has no entries left
            if #location.details == 0 then
                table.remove(notebookData.locations, locIndex)
            end
            break
        end
    end
end


ItemNotebook = ItemNotebook or {}
if ItemNotebook._onFillInventoryObjectContextMenu then Events.OnFillInventoryObjectContextMenu.Remove(ItemNotebook._onFillInventoryObjectContextMenu) end
ItemNotebook._onFillInventoryObjectContextMenu = OnFillInventoryObjectContextMenu
Events.OnFillInventoryObjectContextMenu.Add(ItemNotebook._onFillInventoryObjectContextMenu)