-- ================================================
-- 🎯 SMART LOOT CONTROLLER v1.0
-- ⚡ CONTROL WHAT ANY ENEMY DROPS - MOBILE WORKING
-- ================================================

-- Mobile optimization
local IS_MOBILE = game:GetService("UserInputService").TouchEnabled
if IS_MOBILE then task.wait(3) end

local Players = game:GetService("Players")
local plr = Players.LocalPlayer
local lootMemory = {}
local active = false

-- نظام الجوائز الذكي
local SmartLoot = {
    activeRules = {},
    enemyDatabase = {},
    customDrops = {},
    session = math.random(10000, 99999)
}

-- ================================================
-- 🔍 اكتشاف الكائنات القابلة للقتل
-- ================================================

local function detectKillableEntities()
    print("🔍 Scanning for killable entities...")
    
    local entities = {
        mobs = {},
        npcs = {},
        enemies = {},
        bosses = {}
    }
    
    -- البحث في Workspace
    pcall(function()
        for _, item in pairs(game.Workspace:GetChildren()) do
            local name = item.Name:lower()
            
            -- الكائنات التي قد تكون قابلة للقتل
            if item:FindFirstChild("Humanoid") or item:FindFirstChild("Health") then
                -- التصنيف الذكي
                if name:find("boss") or name:find("demon") or name:find("dragon") then
                    table.insert(entities.bosses, {
                        obj = item,
                        name = item.Name,
                        type = "boss"
                    })
                    
                elseif name:find("mob") or name:find("enemy") or name:find("zombie") then
                    table.insert(entities.mobs, {
                        obj = item,
                        name = item.Name,
                        type = "mob"
                    })
                    
                elseif name:find("npc") or item:FindFirstChild("NPC") then
                    table.insert(entities.npcs, {
                        obj = item,
                        name = item.Name,
                        type = "npc"
                    })
                    
                else
                    table.insert(entities.enemies, {
                        obj = item,
                        name = item.Name,
                        type = "enemy"
                    })
                end
            end
        end
    end)
    
    -- البحث في مجلدات خاصة
    local enemyFolders = {"Enemies", "Mobs", "NPCs", "Bosses"}
    for _, folderName in pairs(enemyFolders) do
        local folder = game.Workspace:FindFirstChild(folderName)
        if folder then
            for _, enemy in pairs(folder:GetChildren()) do
                table.insert(entities.enemies, {
                    obj = enemy,
                    name = enemy.Name,
                    type = folderName:lower()
                })
            end
        end
    end
    
    print("✅ Entities found:")
    print("  Mobs:", #entities.mobs)
    print("  NPCs:", #entities.npcs)
    print("  Enemies:", #entities.enemies)
    print("  Bosses:", #entities.bosses)
    
    -- تخزين في الذاكرة
    SmartLoot.enemyDatabase = entities
    
    return entities
end

-- ================================================
-- 🎯 نظام اعتراض الجوائز
-- ================================================

local function setupLootInterceptor()
    print("🎯 Setting up loot interceptor...")
    
    -- 1. مراقبة تغييرات صحة الكائنات
    local function monitorHealthChanges()
        for category, enemies in pairs(SmartLoot.enemyDatabase) do
            for _, enemyData in pairs(enemies) do
                local enemy = enemyData.obj
                
                pcall(function()
                    local humanoid = enemy:FindFirstChild("Humanoid")
                    if humanoid then
                        -- مراقبة تغيير الصحة
                        humanoid.HealthChanged:Connect(function(health)
                            if health <= 0 then
                                -- الكائن مات!
                                task.wait(0.5) -- تأخير بسيط
                                
                                if active then
                                    -- تنفيذ قواعد الجوائز المخصصة
                                    executeCustomLoot(enemyData)
                                end
                            end
                        end)
                    end
                end)
            end
        end
    end
    
    -- 2. مراقبة RemoteEvents الخاصة بالجوائز
    local function monitorLootRemotes()
        for _, service in pairs(game:GetChildren()) do
            pcall(function()
                for _, item in pairs(service:GetDescendants()) do
                    if item:IsA("RemoteEvent") then
                        local name = item.Name:lower()
                        if name:find("reward") or name:find("drop") or 
                           name:find("loot") or name:find("give") then
                            
                            -- اعتراض RemoteEvent
                            local originalFire = item.FireServer
                            
                            item.FireServer = function(self, ...)
                                local args = {...}
                                
                                if active then
                                    print("🎁 Loot remote intercepted:", item.Name)
                                    
                                    -- تعديل الجوائز حسب القواعد
                                    local modified = modifyLootArgs(args)
                                    if modified then
                                        return originalFire(self, unpack(modified))
                                    end
                                end
                                
                                return originalFire(self, ...)
                            end
                            
                            print("✅ Hooked loot remote:", item.Name)
                        end
                    end
                end
            end)
        end
    end
    
    -- 3. مراقبة تغييرات البيانات
    local function monitorDataChanges()
        task.spawn(function()
            while active do
                -- مراقبة تغييرات في إحصائيات اللاعب
                pcall(function()
                    if plr:FindFirstChild("leaderstats") then
                        local stats = plr.leaderstats
                        for _, value in pairs(stats:GetChildren()) do
                            -- تسجيل التغييرات
                            if not lootMemory[value.Name] then
                                lootMemory[value.Name] = value.Value
                            elseif lootMemory[value.Name] ~= value.Value then
                                print("💰 Stats changed:", value.Name, 
                                      lootMemory[value.Name], "→", value.Value)
                                lootMemory[value.Name] = value.Value
                            end
                        end
                    end
                end)
                
                task.wait(1)
            end
        end)
    end
    
    -- تشغيل كل المراقبات
    monitorHealthChanges()
    monitorLootRemotes()
    monitorDataChanges()
    
    print("✅ Loot interceptor ready!")
end

-- ================================================
-- 🎁 تنفيذ الجوائز المخصصة
-- ================================================

local function executeCustomLoot(enemyData)
    local enemyName = enemyData.name
    local enemyType = enemyData.type
    
    print("🎯 Enemy killed:", enemyName)
    
    -- التحقق من وجود قواعد مخصصة لهذا النوع
    local rules = SmartLoot.activeRules[enemyType] or 
                  SmartLoot.activeRules["default"] or 
                  SmartLoot.activeRules[enemyName]
    
    if rules then
        print("🎁 Applying custom loot rules...")
        
        -- تنفيذ كل قاعدة
        for itemName, amount in pairs(rules) do
            giveCustomReward(itemName, amount)
            print("  + " .. amount .. " " .. itemName)
        end
        
        -- إشعار
        showLootNotification(enemyName, rules)
        
    else
        -- استخدام القواعد الافتراضية
        local defaultLoot = {
            coins = math.random(10, 100),
            exp = math.random(5, 50)
        }
        
        for itemName, amount in pairs(defaultLoot) do
            giveCustomReward(itemName, amount)
        end
    end
end

local function giveCustomReward(itemName, amount)
    -- محاولة منح الجائزة بطرق مختلفة
    
    -- الطريقة 1: عبر RemoteEvent
    pcall(function()
        for _, service in pairs(game:GetChildren()) do
            for _, item in pairs(service:GetDescendants()) do
                if item:IsA("RemoteEvent") then
                    local name = item.Name:lower()
                    if name:find("give") or name:find("add") then
                        item:FireServer({
                            player = plr,
                            item = itemName,
                            amount = amount
                        })
                        return true
                    end
                end
            end
        end
    end)
    
    -- الطريقة 2: تعديل القيم مباشرة
    pcall(function()
        if plr:FindFirstChild("leaderstats") then
            local stats = plr.leaderstats
            local value = stats:FindFirstChild(itemName)
            if value and value:IsA("NumberValue") then
                value.Value = value.Value + amount
                return true
            end
        end
    end)
    
    -- الطريقة 3: مجلد البيانات
    pcall(function()
        for _, folderName in pairs({"Data", "PlayerData"}) do
            local folder = plr:FindFirstChild(folderName)
            if folder then
                local value = folder:FindFirstChild(itemName)
                if value and value:IsA("NumberValue") then
                    value.Value = value.Value + amount
                    return true
                end
            end
        end
    end)
    
    return false
end

-- ================================================
-- 📱 الواجهة الرئيسية للهاتف
-- ================================================

local function createMobileLootUI()
    -- تنظيف الواجهات القديمة
    pcall(function()
        for _, gui in pairs(plr.PlayerGui:GetChildren()) do
            if gui.Name:find("LootController") then
                gui:Destroy()
            end
        end
    end)
    
    local gui = Instance.new("ScreenGui")
    gui.Name = "LootControllerMobile"
    gui.ResetOnSpawn = false
    
    -- الإطار الرئيسي
    local main = Instance.new("Frame")
    main.Size = UDim2.new(0.95, 0, 0.5, 0)
    main.Position = UDim2.new(0.025, 0, 0.25, 0)
    main.BackgroundColor3 = Color3.fromRGB(30, 30, 50)
    main.BorderSizePixel = 2
    main.BorderColor3 = Color3.fromRGB(0, 200, 255)
    
    -- العنوان
    local title = Instance.new("TextLabel")
    title.Text = "🎯 SMART LOOT CONTROLLER"
    title.Size = UDim2.new(1, 0, 0.1, 0)
    title.BackgroundColor3 = Color3.fromRGB(0, 150, 200)
    title.TextColor3 = Color3.new(1, 1, 1)
    title.Font = Enum.Font.GothamBold
    title.TextSize = IS_MOBILE and 14 or 16
    
    -- زر التشغيل/الإيقاف
    local toggleBtn = Instance.new("TextButton")
    toggleBtn.Text = "▶️ START LOOT CONTROL"
    toggleBtn.Size = UDim2.new(0.9, 0, 0.15, 0)
    toggleBtn.Position = UDim2.new(0.05, 0, 0.15, 0)
    toggleBtn.BackgroundColor3 = Color3.fromRGB(0, 200, 0)
    toggleBtn.TextColor3 = Color3.new(1, 1, 1)
    toggleBtn.Font = Enum.Font.GothamBold
    
    -- نوع العدو
    local enemyTypeInput = Instance.new("TextBox")
    enemyTypeInput.PlaceholderText = "Enemy type (mob, boss, npc, all)"
    enemyTypeInput.Text = "all"
    enemyTypeInput.Size = UDim2.new(0.9, 0, 0.1, 0)
    enemyTypeInput.Position = UDim2.new(0.05, 0, 0.35, 0)
    enemyTypeInput.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
    enemyTypeInput.TextColor3 = Color3.new(1, 1, 1)
    
    -- اسم الجائزة
    local lootNameInput = Instance.new("TextBox")
    lootNameInput.PlaceholderText = "Loot name (coins, gems, exp, etc)"
    lootNameInput.Text = "coins"
    lootNameInput.Size = UDim2.new(0.9, 0, 0.1, 0)
    lootNameInput.Position = UDim2.new(0.05, 0, 0.5, 0)
    lootNameInput.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
    lootNameInput.TextColor3 = Color3.new(1, 1, 1)
    
    -- كمية الجائزة
    local amountInput = Instance.new("TextBox")
    amountInput.PlaceholderText = "Amount (number)"
    amountInput.Text = "100"
    amountInput.Size = UDim2.new(0.9, 0, 0.1, 0)
    amountInput.Position = UDim2.new(0.05, 0, 0.65, 0)
    amountInput.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
    amountInput.TextColor3 = Color3.new(1, 1, 1)
    
    -- زر إضافة قاعدة
    local addRuleBtn = Instance.new("TextButton")
    addRuleBtn.Text = "➕ ADD LOOT RULE"
    addRuleBtn.Size = UDim2.new(0.9, 0, 0.1, 0)
    addRuleBtn.Position = UDim2.new(0.05, 0, 0.8, 0)
    addRuleBtn.BackgroundColor3 = Color3.fromRGB(200, 100, 0)
    addRuleBtn.TextColor3 = Color3.new(1, 1, 1)
    addRuleBtn.Font = Enum.Font.GothamBold
    
    -- حالة النظام
    local status = Instance.new("TextLabel")
    status.Text = "Session: " .. SmartLoot.session .. "\nReady to configure loot..."
    status.Size = UDim2.new(0.9, 0, 0.1, 0)
    status.Position = UDim2.new(0.05, 0, 0.92, 0)
    status.BackgroundTransparency = 1
    status.TextColor3 = Color3.fromRGB(0, 255, 0)
    status.Font = Enum.Font.Code
    status.TextSize = 10
    status.TextWrapped = true
    
    -- التجميع
    title.Parent = main
    toggleBtn.Parent = main
    enemyTypeInput.Parent = main
    lootNameInput.Parent = main
    amountInput.Parent = main
    addRuleBtn.Parent = main
    status.Parent = main
    main.Parent = gui
    gui.Parent = plr.PlayerGui
    
    -- ================================================
    -- وظائف الأزرار
    -- ================================================
    
    -- زر التشغيل/الإيقاف
    toggleBtn.MouseButton1Click:Connect(function()
        active = not active
        
        if active then
            toggleBtn.Text = "⏸️ STOP LOOT CONTROL"
            toggleBtn.BackgroundColor3 = Color3.fromRGB(200, 0, 0)
            status.Text = "✅ LOOT CONTROL ACTIVE!\nKill enemies to get custom loot"
            
            -- تشغيل النظام
            setupLootInterceptor()
            showNotification("🎯 Loot control ACTIVATED!")
            
        else
            toggleBtn.Text = "▶️ START LOOT CONTROL"
            toggleBtn.BackgroundColor3 = Color3.fromRGB(0, 200, 0)
            status.Text = "❌ LOOT CONTROL INACTIVE\nPress START to activate"
            showNotification("⏸️ Loot control STOPPED")
        end
    end)
    
    -- زر إضافة قاعدة
    addRuleBtn.MouseButton1Click:Connect(function()
        local enemyType = enemyTypeInput.Text:lower()
        local lootName = lootNameInput.Text:lower()
        local amount = tonumber(amountInput.Text)
        
        if not enemyType or enemyType == "" then
            enemyType = "all"
        end
        
        if not lootName or lootName == "" then
            lootName = "coins"
        end
        
        if not amount then
            amount = 100
        end
        
        -- إضافة القاعدة
        if not SmartLoot.activeRules[enemyType] then
            SmartLoot.activeRules[enemyType] = {}
        end
        
        SmartLoot.activeRules[enemyType][lootName] = amount
        
        -- تحديث الحالة
        status.Text = "✅ RULE ADDED!\n" .. enemyType .. " → " .. lootName .. ": " .. amount
        
        -- إشعار
        showNotification("➕ Rule: " .. enemyType .. " gives " .. amount .. " " .. lootName)
        
        print("📝 Loot rule added:", enemyType, "->", lootName, ":", amount)
    end)
    
    -- جعل الواجهة قابلة للسحب (للجوال)
    makeDraggable(title, main)
    
    return gui
end

-- ================================================
-- 🛠️ وظائف مساعدة
-- ================================================

local function showNotification(message)
    local notify = Instance.new("TextLabel")
    notify.Text = message
    notify.Size = UDim2.new(0.8, 0, 0.08, 0)
    notify.Position = UDim2.new(0.1, 0, 0.1, 0)
    notify.BackgroundColor3 = Color3.fromRGB(0, 100, 200)
    notify.TextColor3 = Color3.new(1, 1, 1)
    notify.Font = Enum.Font.GothamBold
    notify.Parent = plr.PlayerGui
    
    task.wait(3)
    pcall(function() notify:Destroy() end)
end

local function showLootNotification(enemyName, lootTable)
    local message = "🎁 " .. enemyName .. " dropped:\n"
    for item, amount in pairs(lootTable) do
        message = message .. "• " .. amount .. " " .. item .. "\n"
    end
    
    local notify = Instance.new("TextLabel")
    notify.Text = message
    notify.Size = UDim2.new(0.7, 0, 0.15, 0)
    notify.Position = UDim2.new(0.15, 0, 0.15, 0)
    notify.BackgroundColor3 = Color3.fromRGB(0, 150, 0)
    notify.TextColor3 = Color3.new(1, 1, 1)
    notify.Font = Enum.Font.Gotham
    notify.TextSize = 12
    notify.Parent = plr.PlayerGui
    
    task.wait(5)
    pcall(function() notify:Destroy() end)
end

local function modifyLootArgs(args)
    -- تعديل بيانات الجوائز حسب القواعد
    if #args > 0 then
        local firstArg = args[1]
        
        if type(firstArg) == "table" then
            -- البحث عن نوع العدو في البيانات
            local enemyType = firstArg.enemyType or firstArg.type or "default"
            
            -- تطبيق القواعد
            local rules = SmartLoot.activeRules[enemyType] or 
                         SmartLoot.activeRules["all"] or 
                         SmartLoot.activeRules["default"]
            
            if rules then
                -- استبدال الجوائز
                for lootName, amount in pairs(rules) do
                    firstArg[lootName] = amount
                end
                
                args[1] = firstArg
                return args
            end
        end
    end
    
    return nil
end

local function makeDraggable(dragArea, frame)
    local dragging = false
    local dragStart, startPos
    
    dragArea.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    
    dragArea.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale, 
                startPos.X.Offset + delta.X,
                startPos.Y.Scale, 
                startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- ================================================
-- 📱 التنفيذ الرئيسي
-- ================================================

print("\n" .. string.rep("=", 50))
print("🎯 SMART LOOT CONTROLLER v1.0")
print("⚡ Control what any enemy drops")
print("📱 Mobile Optimized")
print(string.rep("=", 50))

-- الانتظار للتحميل
task.wait(2)

-- اكتشاف الكائنات القابلة للقتل
detectKillableEntities()

-- إنشاء الواجهة
createMobileLootUI()

-- إشعار البدء
showNotification("🎯 Loot Controller Ready!\nConfigure rules then START")

print("\n✅ SYSTEM READY!")
print("1. Enter enemy type (mob, boss, npc, all)")
print("2. Enter loot name (coins, gems, etc)")
print("3. Enter amount")
print("4. Click ADD RULE")
print("5. Click START to activate")
print("6. Kill enemies to get custom loot!")

-- تصدير API
_G.addLootRule = function(enemyType, lootName, amount)
    if not SmartLoot.activeRules[enemyType] then
        SmartLoot.activeRules[enemyType] = {}
    end
    SmartLoot.activeRules[enemyType][lootName] = amount
    return "Rule added: " .. enemyType .. " -> " .. lootName .. ": " .. amount
end

_G.startLootControl = function()
    active = true
    setupLootInterceptor()
    return "Loot control STARTED"
end

_G.stopLootControl = function()
    active = false
    return "Loot control STOPPED"
end

_G.getRules = function()
    return SmartLoot.activeRules
end

return "🎯 Smart Loot Controller v1.0 LOADED"
