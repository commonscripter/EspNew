-- ESP Script for High-Income Podiums (10M+/s) - Shows Only Best Outside Player's Base
-- Highlights only the podium with the highest generation rate >= $10M/s across other bases.
-- Excludes local player's plot and friends' plots.
-- Resets every 0.5 seconds and cleans up old ESP to avoid duplicates.
-- Place this in StarterPlayerScripts or use an executor.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- Threshold and tracking
local MIN_GENERATION = 10
local bestPodium = nil
local bestGeneration = 0
local currentHighlightedPodium = nil

-- ESP styling
local ESP_COLOR = Color3.fromRGB(0, 255, 0)  -- Green highlight
local TEXT_COLOR = Color3.fromRGB(255, 255, 0)  -- Yellow text like in images
local TEXT_SIZE = 24
local TEXT_FONT = Enum.Font.SourceSansBold

-- Normalization and parsing functions
local function normalize(str)
    return string.lower(string.gsub(str or "", "^%s*(.-)%s*$", "%1"))
end

local function extractNameFromLabel(text)
    if not text then return nil end
    local patterns = {
        "^(.-)'s Base$",      -- "Angel's Base"
        "^Base of (.-)$",    -- "Base of Angel"
        "^(.-) Plot$",       -- "Angel Plot"
        "^(.-) Base$"        -- "Angel Base"
    }
    for _, pattern in ipairs(patterns) do
        local nameOnly = text:match(pattern)
        if nameOnly and nameOnly ~= "" then
            return nameOnly
        end
    end
    return text  -- Fallback to full text if no match
end

local function getPlotOwnerText(plot)
    local success, text = pcall(function()
        return plot.PlotSign.SurfaceGui.Frame.TextLabel.Text
    end)
    if success then
        return text
    end
    return nil
end

-- Parse generation text to millions (e.g., "$1M/s" -> 1, "$750K/s" -> 0.75)
local function parseGeneration(text)
    if not text then return 0 end
    local cleanedText = string.gsub(text, "%s+", "")  -- Remove spaces
    local _, numStr, unit = cleanedText:match("^(.-)%$?([%d%.]+)([kKmMbB])/s")
    if numStr and unit then
        local num = tonumber(numStr) or 0
        local unitLower = string.lower(unit)
        if unitLower == "k" then
            num = num / 1000
        elseif unitLower == "m" then
            num = num
        elseif unitLower == "b" then
            num = num * 1000
        end
        return num
    end
    return 0
end

-- Create text ESP (BillboardGui)
local function createTextESP(parent, text, position)
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "GenerationESP"
    billboard.Parent = parent
    billboard.Adornee = parent
    billboard.Size = UDim2.new(0, 200, 0, 50)
    billboard.StudsOffset = position or Vector3.new(0, 5, 0)  -- Offset above the podium
    billboard.AlwaysOnTop = true

    local textLabel = Instance.new("TextLabel")
    textLabel.Parent = billboard
    textLabel.Size = UDim2.new(1, 0, 1, 0)
    textLabel.BackgroundTransparency = 1
    textLabel.Text = text
    textLabel.TextColor3 = TEXT_COLOR
    textLabel.TextScaled = true
    textLabel.Font = TEXT_FONT
    textLabel.TextStrokeTransparency = 0
    textLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)  -- Black stroke for visibility
end

-- Apply ESP to a podium
local function applyESP(podium, genText, genValue)
    -- Add Highlight outline
    local highlight = Instance.new("Highlight")
    highlight.Name = "HighIncomeHighlight"
    highlight.Parent = podium
    highlight.FillColor = ESP_COLOR
    highlight.OutlineColor = ESP_COLOR
    highlight.FillTransparency = 0.5
    highlight.OutlineTransparency = 0

    -- Add text ESP
    local genDisplay = genText .. " (" .. math.floor(genValue) .. "M/s)"
    createTextESP(podium, genDisplay, Vector3.new(0, 3, 0))

    print("✅ Highlighted best podium: " .. genDisplay)
end

-- Clean up ESP from a podium
local function cleanupESP(podium)
    if podium then
        local highlight = podium:FindFirstChild("HighIncomeHighlight")
        if highlight then
            highlight:Destroy()
        end
        local esp = podium:FindFirstChild("GenerationESP")
        if esp then
            esp:Destroy()
        end
        print("🧹 Cleaned up old ESP from podium")
    end
end

-- Check if a plot belongs to the local player or a friend
local function isPlayerPlot(plot)
    local ownerText = getPlotOwnerText(plot)
    if ownerText and ownerText ~= "" then
        local extractedName = normalize(extractNameFromLabel(ownerText))
        local playerName = normalize(LocalPlayer.DisplayName)
        if extractedName == playerName then
            return true  -- Local player's plot
        end
        -- Check if the plot owner is a friend
        local success, userId = pcall(function()
            return Players:GetUserIdFromNameAsync(extractedName)
        end)
        if success and userId then
            local isFriend = LocalPlayer:IsFriendsWith(userId)
            if isFriend then
                print("⭕ Skipping friend’s plot: " .. extractedName)
                return true  -- Friend's plot
            end
        else
            print("⚠️ Could not retrieve user ID for: " .. extractedName)
        end
    end
    return false
end

-- Scan and update the best podium
local function scanPodiums()
    -- Always clean up the current highlighted podium at the start of each scan
    cleanupESP(currentHighlightedPodium)

    bestPodium = nil
    bestGeneration = 0

    for _, plot in pairs(workspace:FindFirstChild("Plots") and workspace.Plots:GetChildren() or {}) do
        if not isPlayerPlot(plot) then  -- Skip player's and friends' plots
            local podiumsFolder = plot:FindFirstChild("AnimalPodiums")
            if podiumsFolder then
                for _, podium in ipairs(podiumsFolder:GetChildren()) do
                    local success, genText = pcall(function()
                        local base = podium:FindFirstChild("Base")
                        if not base then return nil end
                        local spawn = base:FindFirstChild("Spawn")
                        if not spawn then return nil end
                        local attachment = spawn:FindFirstChild("Attachment")
                        if not attachment then return nil end
                        local overhead = attachment:FindFirstChild("AnimalOverhead")
                        if not overhead then return nil end
                        local generation = overhead:FindFirstChild("Generation")
                        if not generation or not generation:IsA("TextLabel") then return nil end
                        return generation.Text
                    end)

                    if success and genText then
                        local genValue = parseGeneration(genText)
                        if genValue >= MIN_GENERATION and genValue > bestGeneration then
                            bestGeneration = genValue
                            bestPodium = podium
                        end
                    end
                end
            end
        end
    end

    -- Update current and apply ESP if a best is found
    currentHighlightedPodium = bestPodium
    if bestPodium and bestGeneration >= MIN_GENERATION then
        applyESP(bestPodium, bestPodium.Base.Spawn.Attachment.AnimalOverhead.Generation.Text, bestGeneration)
    end
end

-- Initial scan
scanPodiums()

-- Re-scan periodically (every 0.5 seconds) for new/changed podiums
spawn(function()
    while true do
        wait(0.5)
        scanPodiums()
    end
end)

-- Optional: Listen for new plots
if workspace:FindFirstChild("Plots") then
    workspace.Plots.ChildAdded:Connect(function(newPlot)
        wait(1)  -- Brief delay for loading
        scanPodiums()
    end)
end

print("🔍 ESP Script loaded! Showing only the best 10M+/s podium outside your base and friends' bases, refreshing every 0.5s with cleanup...")
