local drive = peripheral.find("drive")

if not drive then
    error("No disk drive found")
end

if not fs.exists("/disk/card.dat") then
    error("No bank card inserted")
end

local file = fs.open("/disk/card.dat", "r")
local data = textutils.unserialize(file.readAll())
file.close()

if not data then
    error("Invalid card")
end

print("BANK CARD")
print("----------------")
print("Account ID: " .. data.accountId)
print("Login: " .. data.username)
print("Card type: " .. data.cardType)
