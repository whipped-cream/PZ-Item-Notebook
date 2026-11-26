require "ISUI/ISCollapsableWindow"
require "ISUI/ISScrollingListBox"
require "ISUI/ISButton"
require "ISUI/ISTextEntryBox"

--============================================================
-- Derived list box subclass (matches the pattern every vanilla/modded
-- list box uses — never instantiate ISScrollingListBox directly)
--============================================================
ItemNotebookUI_ListBox = ISScrollingListBox:derive("ItemNotebookUI_ListBox")
local ListBox = ItemNotebookUI_ListBox

function ListBox:new(x, y, width, height)
    local o = ISScrollingListBox.new(self, x, y, width, height)
    return o
end

function ListBox:rowAt(x, y)
    if #self.items == 0 then return -1 end
    local row = math.floor((y + self:getYScroll()) / self.itemheight) + 1
    if row < 1 or row > #self.items then return -1 end
    return row
end

function ListBox:onRightMouseUp(x, y)
    local row = self:rowAt(x, y)
    if row == -1 then return end

    self.selected = row

    if self.onRowRightClick then
        self:onRowRightClick(row, x, y)
    end
end

--============================================================
ItemNotebookUI = ISCollapsableWindow:derive("ItemNotebookUI");

local ROW_ICON_SIZE = 32
local ICON_COL_WIDTH = ROW_ICON_SIZE + 8
local NAME_GROWTH_SHARE = 0.7
local DIST_GROWTH_SHARE = 0.3

function ItemNotebookUI:initialise()
    ISCollapsableWindow.initialise(self)
    ItemNotebookUI.createChildren(self)
end

function ItemNotebookUI:createChildren()
    if self._childrenCreated then return end
    self._childrenCreated = true

    ISCollapsableWindow.createChildren(self)

    local titleBarHeight = self:titleBarHeight()
    local rh = self:resizeWidgetHeight()
    local headerHgt = getTextManager():getFontHeight(UIFont.Small) + 6
    local searchHgt = 28

    self.headerHgt = headerHgt
    self.searchHgt = searchHgt
    self.baseWindowWidth = self.width
    self.baseNameWidth = math.max(80, self.width - ICON_COL_WIDTH - 90)
    self.baseDistWidth = 90

    self.column1 = 0
    self.column2 = ICON_COL_WIDTH
    self.column3 = self.column2 + self.baseNameWidth

    -- Search box, above the column headers
    self.searchBox = ISTextEntryBox:new("", 4, titleBarHeight + 2, self.width - 8, searchHgt - 4)
    self.searchBox:initialise()
    self.searchBox:instantiate()
    self.searchBox.font = UIFont.Small

    local window = self
    self.searchBox.onTextChange = function(searchSelf)
        window:applyFilter()
    end

    self:addChild(self.searchBox)

    local headerY = titleBarHeight + searchHgt

    self.iconHeader = ISButton:new(self.column1, headerY, ICON_COL_WIDTH, headerHgt, "", nil, nil)
    self.iconHeader:initialise()
    self.iconHeader.borderColor.a = 0.2
    self:addChild(self.iconHeader)

    self.nameHeader = ISButton:new(self.column2, headerY, self.baseNameWidth, headerHgt, "Item", nil, nil)
    self.nameHeader:initialise()
    self.nameHeader.borderColor.a = 0.2
    self:addChild(self.nameHeader)

    self.distHeader = ISButton:new(self.column3, headerY, self.baseDistWidth, headerHgt, "Distance", nil, nil)
    self.distHeader:initialise()
    self.distHeader.borderColor.a = 0.2
    self:addChild(self.distHeader)

    local listY = headerY + headerHgt
    local listHeight = self.height - listY - rh

    self.scrollingList = ItemNotebookUI_ListBox:new(0, listY, self.width, listHeight)
    self.scrollingList:initialise()
    self.scrollingList.itemheight = math.max(ROW_ICON_SIZE + 8, getTextManager():getFontHeight(UIFont.Small) + 8)
    self.scrollingList.font = UIFont.Small
    self.scrollingList.drawBorder = false
    self.scrollingList.background = false
    self.scrollingList.backgroundColor = {r=0, g=0, b=0, a=0.7}
    self.scrollingList.selected = 0

    local window = self
    self.scrollingList.doDrawItem = function(listSelf, y, item, alt)
        return window:drawRow(listSelf, y, item, alt)
    end

    self.scrollingList.doDrawItem = function(listSelf, y, item, alt)
        return window:drawRow(listSelf, y, item, alt)
    end

    self.scrollingList.onRowRightClick = function(listSelf, row, x, y)
        window:onRowRightClick(listSelf, row, x, y)
    end

    self:addChild(self.scrollingList)

    self:populate()
end

function ItemNotebookUI:getIconTexture(iconName)
    if not iconName then return nil end

    self.iconTextureCache = self.iconTextureCache or {}

    if self.iconTextureCache[iconName] ~= nil then
        return self.iconTextureCache[iconName] or nil
    end

    local tex = getTexture(iconName)
    self.iconTextureCache[iconName] = tex or false
    return tex
end

function ItemNotebookUI:truncateText(text, maxWidth, font)
    local tm = getTextManager()
    if tm:MeasureStringX(font, text) <= maxWidth then
        return text
    end

    local ellipsis = "..."
    local ellipsisWidth = tm:MeasureStringX(font, ellipsis)

    -- binary search-ish trim: shrink one character at a time from the end
    local truncated = text
    while #truncated > 0 do
        truncated = truncated:sub(1, #truncated - 1)
        local w = tm:MeasureStringX(font, truncated .. ellipsis)
        if w <= maxWidth then
            return truncated .. ellipsis
        end
    end

    return ellipsis
end

function ItemNotebookUI:getDistanceText(location)
    if not location or not location.pos then
        return "?"
    end

    local playerObj = getSpecificPlayer(0)
    if not playerObj then
        return "?"
    end

    local pos = location.pos
    local dx = playerObj:getX() - pos.x
    local dy = playerObj:getY() - pos.y

    -- ignoring Z (floor) for now — treating distance as horizontal only,
    -- since being one floor up/down at the same x/y shouldn't show as "0m away"
    -- but full 3D distance would also be misleading across floors. Horizontal-only
    -- matches how most in-game distance indicators behave.
    local dist = math.sqrt(dx * dx + dy * dy)

    return string.format("%.0fm", dist)
end

function ItemNotebookUI:drawRow(listSelf, y, item, alt)
    local rowHgt = item.height or listSelf.itemheight
    local entry = item.item
    local fontHgt = getTextManager():getFontHeight(listSelf.font)

    -- Selection / hover / alt-row shading — vanilla-style transparent overlays
    if listSelf.selected == item.index then
        listSelf:drawRect(0, y, listSelf:getWidth(), rowHgt, 0.2, 1.0, 1.0, 1.0)
    elseif listSelf.mouseoverselected == item.index and listSelf:isMouseOver() then
        listSelf:drawRect(0, y, listSelf:getWidth(), rowHgt, 0.1, 1.0, 1.0, 1.0)
    elseif alt then
        listSelf:drawRect(0, y, listSelf:getWidth(), rowHgt, 0.05, 1.0, 1.0, 1.0)
    end

    listSelf:drawRect(0, y + rowHgt - 1, listSelf:getWidth(), 1, 0.3, 0, 0, 0)

    -- Column 1: item icon
    local iconY = y + (rowHgt - ROW_ICON_SIZE) / 2
    local tex = entry and self:getIconTexture(entry.iconName)
    if tex then
        listSelf:drawTextureScaled(tex, self.column1 + 4, iconY, ROW_ICON_SIZE, ROW_ICON_SIZE, 1, 1, 1, 1)
    else
        listSelf:drawRectBorder(self.column1 + 4, iconY, ROW_ICON_SIZE, ROW_ICON_SIZE, 0.6, 0.7, 0.7, 0.7)
        listSelf:drawRect(self.column1 + 4, iconY, ROW_ICON_SIZE, ROW_ICON_SIZE, 0.3, 0.3, 0.3, 0.3)
    end

    -- Column 2: item name, truncated to fit
    local textY = y + (rowHgt - fontHgt) / 2
    local rawName = entry and entry.name or "Unknown item"
    local maxNameWidth = (self.column3 - self.column2) - 8
    local name = self:truncateText(rawName, maxNameWidth, listSelf.font)
    listSelf:drawText(name, self.column2 + 4, textY, 0.9, 0.9, 0.9, 1, listSelf.font)

    -- Column 3: distance
    local distText = self:getDistanceText(entry and entry.location)
    listSelf:drawText(distText, self.column3 + 4, textY, 0.7, 0.7, 0.7, 1, listSelf.font)

    return y + rowHgt
end

function ItemNotebookUI:onResize()
    ISCollapsableWindow.onResize(self)

    local titleBarHeight = self:titleBarHeight()
    local rh = self:resizeWidgetHeight()

    local growth = math.max(0, self.width - self.baseWindowWidth)
    local nameWidth = self.baseNameWidth + growth * NAME_GROWTH_SHARE
    local distWidth = self.baseDistWidth + growth * DIST_GROWTH_SHARE

    self.column3 = self.column2 + nameWidth

    self.searchBox:setWidth(self.width - 8)

    self.nameHeader:setWidth(nameWidth)
    self.distHeader:setX(self.column3)
    self.distHeader:setWidth(distWidth)

    self.scrollingList:setWidth(self.width)
    self.scrollingList:setHeight(self.height - titleBarHeight - self.searchHgt - self.headerHgt - rh)
end

function ItemNotebookUI:populate()
    self.allEntries = {}

    if self.notebook then
        local data = self.notebook:getModData()
        local notebookData = data.ItemNotebook

        if notebookData and notebookData.locations then
            for _, location in ipairs(notebookData.locations) do
                for _, detail in ipairs(location.details or {}) do
                    table.insert(self.allEntries, {
                        name = detail.count and detail.count > 1
                            and (detail.name .. " x" .. detail.count)
                            or detail.name,
                        fullType = detail.fullType,
                        iconName = detail.iconName,
                        location = location,
                        detail = detail,
                    })
                end
            end
        end
    end

    self:applyFilter()
end

function ItemNotebookUI:applyFilter()
    self.scrollingList:clear()

    local query = self.searchBox and self.searchBox:getText() or ""
    query = query:lower()

    for _, entry in ipairs(self.allEntries or {}) do
        if query == "" or entry.name:lower():find(query, 1, true) then
            self.scrollingList:addItem(entry.name, entry)
        end
    end
end

function ItemNotebookUI:onSearchTextChange()
    self:applyFilter()
end

function ItemNotebookUI:eraseEntry(entry)
    self.eraseEntryExternal(self.notebook, entry)
    self:populate()
end

function ItemNotebookUI:playerHasEraser()
    local playerObj = getSpecificPlayer(0)
    if not playerObj then return false end
    local inv = playerObj:getInventory()
    return inv:getFirstTagRecurse(ItemTag.ERASER) ~= nil
end

function ItemNotebookUI:onRowRightClick(listSelf, row, x, y)
    local rowItem = listSelf.items[row]
    if not rowItem then return end
    local entry = rowItem.item
    if not entry then return end

    local absX = listSelf:getAbsoluteX() + x
    local absY = listSelf:getAbsoluteY() + y

    local context = ISContextMenu.get(0, absX, absY)

    local hasEraser = self:playerHasEraser()
    local option = context:addOption(
        "Erase entry",
        self,
        hasEraser and ItemNotebookUI.eraseEntry or nil,
        entry
    )

    if not hasEraser then
        option.notAvailable = true
        context:setOptionEnabled(option, false)
    end
end

function ItemNotebookUI:new(x, y, width, height, notebook, eraseEntry)
    local o = ISCollapsableWindow:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self

    o.title = "Item Notebook"
    o.resizable = true
    o.notebook = notebook
    o.eraseEntryExternal = eraseEntry

    return o
end