-- CENTRAL BANK SERVER
-- CC:Tweaked

local modem = peripheral.find("modem")
local drive = peripheral.find("drive")

if not modem then
    error("ERROR: Modem not found")
end

if not drive then
    error("ERROR: Disk drive not found")
end

local PORT = 4200

modem.open(PORT)

--------------------------------------------------
-- FILES
--------------------------------------------------

local DATA_DIR = "bank"

local ACCOUNTS_FILE =
    DATA_DIR .. "/accounts"

local TRANSACTIONS_FILE =
    DATA_DIR .. "/transactions"

local MERCHANTS_FILE =
    DATA_DIR .. "/merchants"

if not fs.exists(DATA_DIR) then
    fs.makeDir(DATA_DIR)
end

--------------------------------------------------
-- DATABASE
--------------------------------------------------

local accounts = {}
local transactions = {}
local merchants = {}

math.randomseed(
    os.epoch("utc") % 2147483647
)

--------------------------------------------------
-- SAVE DATABASE
--------------------------------------------------

local function saveData()

    local file =
        fs.open(
            ACCOUNTS_FILE,
            "w"
        )

    file.write(
        textutils.serialize(accounts)
    )

    file.close()

    file =
        fs.open(
            TRANSACTIONS_FILE,
            "w"
        )

    file.write(
        textutils.serialize(transactions)
    )

    file.close()

    file =
        fs.open(
            MERCHANTS_FILE,
            "w"
        )

    file.write(
        textutils.serialize(merchants)
    )

    file.close()
end

--------------------------------------------------
-- LOAD DATABASE
--------------------------------------------------

local function loadData()

    if fs.exists(
        ACCOUNTS_FILE
    ) then

        local file =
            fs.open(
                ACCOUNTS_FILE,
                "r"
            )

        accounts =
            textutils.unserialize(
                file.readAll()
            ) or {}

        file.close()
    end

    if fs.exists(
        TRANSACTIONS_FILE
    ) then

        local file =
            fs.open(
                TRANSACTIONS_FILE,
                "r"
            )

        transactions =
            textutils.unserialize(
                file.readAll()
            ) or {}

        file.close()
    end

    if fs.exists(
        MERCHANTS_FILE
    ) then

        local file =
            fs.open(
                MERCHANTS_FILE,
                "r"
            )

        merchants =
            textutils.unserialize(
                file.readAll()
            ) or {}

        file.close()
    end
end

--------------------------------------------------
-- HELPERS
--------------------------------------------------

local function hash(text)

    local result = 5381

    for i = 1, #text do

        result =
            (
                result * 33
                + string.byte(text, i)
            )
            % 2147483647
    end

    return tostring(result)
end

--------------------------------------------------

local function countAccounts()

    local count = 0

    for _ in pairs(accounts) do
        count = count + 1
    end

    return count
end

--------------------------------------------------

local function countMerchants()

    local count = 0

    for _ in pairs(merchants) do
        count = count + 1
    end

    return count
end

--------------------------------------------------

local function generateAccountId()

    local id

    repeat

        id =
            tostring(
                math.random(
                    10000000,
                    99999999
                )
            )

    until not accounts[id]

    return id
end

--------------------------------------------------

local function generateTerminalId()

    local id

    repeat

        id =
            "TERM-"
            .. tostring(
                math.random(
                    100000,
                    999999
                )
            )

    until not merchants[id]

    return id
end

--------------------------------------------------

local function generateTransactionId()

    return
        "TX-"
        .. tostring(
            os.epoch("utc")
        )
        .. "-"
        .. tostring(
            math.random(
                1000,
                9999
            )
        )
end

--------------------------------------------------
-- TRANSACTIONS
--------------------------------------------------

local function addTransaction(
    accountId,
    txType,
    amount,
    device,
    description
)

    local tx = {

        id =
            generateTransactionId(),

        accountId =
            accountId,

        type =
            txType,

        amount =
            amount,

        device =
            device or "BANK",

        description =
            description or "",

        day =
            os.day(),

        time =
            os.time()
    }

    table.insert(
        transactions,
        tx
    )

    return tx
end

--------------------------------------------------
-- ACCOUNT AUTHENTICATION
--------------------------------------------------

local function authenticate(
    accountId,
    passwordHash
)

    local account =
        accounts[accountId]

    if not account then

        return nil,
            "ACCOUNT_NOT_FOUND"
    end

    if account.status ~= "ACTIVE" then

        return nil,
            "CARD_BLOCKED"
    end

    if account.passwordHash
        ~= passwordHash then

        return nil,
            "ACCESS_DENIED"
    end

    return account
end

--------------------------------------------------
-- READ CARD FROM BANK COMPUTER
--------------------------------------------------

local function readBankCard()

    if not fs.exists("/disk/card.dat") then
        return nil
    end

    local file =
        fs.open(
            "/disk/card.dat",
            "r"
        )

    if not file then
        return nil
    end

    local data =
        file.readAll()

    file.close()

    if not data or data == "" then
        return nil
    end

    local card =
        textutils.unserialize(data)

    return card
end

--------------------------------------------------
-- GET ACCOUNT FROM INSERTED CARD
--------------------------------------------------

local function getInsertedAccount()

    local card =
        readBankCard()

    if not card then

        return nil,
            "NO_CARD"
    end

    if not card.accountId then

        return nil,
            "INVALID_CARD"
    end

    local account =
        accounts[card.accountId]

    if not account then

        return nil,
            "ACCOUNT_NOT_FOUND"
    end

    return account, nil
end

--------------------------------------------------
-- REGISTER ACCOUNT / CARD
--------------------------------------------------

local function registerCard(data)

    if not data.username
        or data.username == "" then

        return {
            success = false,
            error =
                "USERNAME_REQUIRED"
        }
    end

    if not data.passwordHash
        or data.passwordHash == "" then

        return {
            success = false,
            error =
                "PASSWORD_REQUIRED"
        }
    end

    --------------------------------------------------
    -- DUPLICATE LOGIN
    --------------------------------------------------

    for _, account
        in pairs(accounts) do

        if account.username
            == data.username then

            return {
                success = false,
                error =
                    "USERNAME_ALREADY_EXISTS"
            }
        end
    end

    --------------------------------------------------
    -- CREATE ACCOUNT
    --------------------------------------------------

    local accountId =
        generateAccountId()

    accounts[accountId] = {

        id =
            accountId,

        username =
            data.username,

        passwordHash =
            data.passwordHash,

        firstName =
            data.firstName or "",

        lastName =
            data.lastName or "",

        balance = 0,

        status =
            "ACTIVE",

        createdDay =
            os.day(),

        createdTime =
            os.time()
    }

    saveData()

    return {

        success = true,

        accountId =
            accountId,

        username =
            data.username,

        passwordHash =
            data.passwordHash,

        firstName =
            data.firstName or "",

        lastName =
            data.lastName or ""
    }
end

--------------------------------------------------
-- BALANCE
--------------------------------------------------

local function getBalance(data)

    local account,
        errorCode =
        authenticate(
            data.accountId,
            data.passwordHash
        )

    if not account then

        return {
            success = false,
            error = errorCode
        }
    end

    return {

        success = true,

        accountId =
            account.id,

        firstName =
            account.firstName,

        lastName =
            account.lastName,

        balance =
            account.balance,

        status =
            account.status
    }
end

--------------------------------------------------
-- DEPOSIT
--------------------------------------------------

local function deposit(data)

    local account =
        accounts[data.accountId]

    if not account then

        return {
            success = false,
            error =
                "ACCOUNT_NOT_FOUND"
        }
    end

    if account.status
        ~= "ACTIVE" then

        return {
            success = false,
            error =
                "CARD_BLOCKED"
        }
    end

    local amount =
        tonumber(
            data.amount
        )

    if not amount
        or amount <= 0 then

        return {
            success = false,
            error =
                "INVALID_AMOUNT"
        }
    end

    account.balance =
        account.balance + amount

    addTransaction(

        account.id,

        "DEPOSIT",

        amount,

        "BANK",

        "Cash deposit"
    )

    saveData()

    return {

        success = true,

        balance =
            account.balance
    }
end

--------------------------------------------------
-- WITHDRAW
--------------------------------------------------

local function withdraw(data)

    local account =
        accounts[data.accountId]

    if not account then

        return {
            success = false,
            error =
                "ACCOUNT_NOT_FOUND"
        }
    end

    if account.status
        ~= "ACTIVE" then

        return {
            success = false,
            error =
                "CARD_BLOCKED"
        }
    end

    local amount =
        tonumber(
            data.amount
        )

    if not amount
        or amount <= 0 then

        return {
            success = false,
            error =
                "INVALID_AMOUNT"
        }
    end

    if account.balance
        < amount then

        return {
            success = false,
            error =
                "INSUFFICIENT_FUNDS"
        }
    end

    account.balance =
        account.balance - amount

    addTransaction(

        account.id,

        "WITHDRAW",

        -amount,

        "BANK",

        "Cash withdrawal"
    )

    saveData()

    return {

        success = true,

        balance =
            account.balance
    }
end

--------------------------------------------------
-- REGISTER STORE / TERMINAL
--------------------------------------------------

local function registerMerchant(data)

    if not data.storeName
        or data.storeName == "" then

        return {
            success = false,
            error =
                "STORE_NAME_REQUIRED"
        }
    end

    local terminalId =
        generateTerminalId()

    merchants[terminalId] = {

        terminalId =
            terminalId,

        storeName =
            data.storeName,

        status =
            "ACTIVE",

        createdDay =
            os.day(),

        createdTime =
            os.time()
    }

    saveData()

    return {

        success = true,

        terminalId =
            terminalId,

        storeName =
            data.storeName
    }
end

--------------------------------------------------
-- CHECK TERMINAL
--------------------------------------------------

local function checkTerminal(
    terminalId
)

    if not terminalId then

        return nil,
            "TERMINAL_ID_REQUIRED"
    end

    local merchant =
        merchants[terminalId]

    if not merchant then

        return nil,
            "TERMINAL_NOT_REGISTERED"
    end

    if merchant.status
        ~= "ACTIVE" then

        return nil,
            "TERMINAL_BLOCKED"
    end

    return merchant
end

--------------------------------------------------
-- PAYMENT
--------------------------------------------------

local function payment(data)

    --------------------------------------------------
    -- TERMINAL
    --------------------------------------------------

    local merchant,
        terminalError =
        checkTerminal(
            data.terminalId
        )

    if not merchant then

        return {
            success = false,
            error = terminalError
        }
    end

    --------------------------------------------------
    -- ACCOUNT
    --------------------------------------------------

    local account,
        accountError =
        authenticate(
            data.accountId,
            data.passwordHash
        )

    if not account then

        return {
            success = false,
            error = accountError
        }
    end

    --------------------------------------------------
    -- AMOUNT
    --------------------------------------------------

    local amount =
        tonumber(
            data.amount
        )

    if not amount
        or amount <= 0 then

        return {
            success = false,
            error =
                "INVALID_AMOUNT"
        }
    end

    --------------------------------------------------
    -- BALANCE
    --------------------------------------------------

    if account.balance
        < amount then

        return {
            success = false,
            error =
                "INSUFFICIENT_FUNDS"
        }
    end

    --------------------------------------------------
    -- DEDUCT
    --------------------------------------------------

    account.balance =
        account.balance - amount

    --------------------------------------------------
    -- TRANSACTION
    --------------------------------------------------

    local tx =
        addTransaction(

            account.id,

            "PAYMENT",

            -amount,

            merchant.terminalId,

            merchant.storeName
        )

    tx.merchant =
        merchant.storeName

    tx.terminalId =
        merchant.terminalId

    saveData()

    return {

        success = true,

        transactionId =
            tx.id,

        merchant =
            merchant.storeName,

        terminalId =
            merchant.terminalId,

        amount =
            amount,

        balance =
            account.balance
    }
end

--------------------------------------------------
-- HISTORY
--------------------------------------------------

local function getHistory(data)

    local account,
        errorCode =
        authenticate(
            data.accountId,
            data.passwordHash
        )

    if not account then

        return {
            success = false,
            error = errorCode
        }
    end

    local result = {}

    local limit =
        tonumber(
            data.limit
        )
        or 10

    for i = #transactions, 1, -1 do

        local tx =
            transactions[i]

        if tx.accountId
            == account.id then

            table.insert(
                result,
                tx
            )

            if #result >= limit then
                break
            end
        end
    end

    return {

        success = true,

        transactions =
            result
    }
end

--------------------------------------------------
-- CARD INFORMATION
--------------------------------------------------

local function checkCard(data)

    local account =
        accounts[data.accountId]

    if not account then

        return {
            success = false,
            error =
                "CARD_NOT_FOUND"
        }
    end

    return {

        success = true,

        accountId =
            account.id,

        firstName =
            account.firstName,

        lastName =
            account.lastName,

        status =
            account.status
    }
end

--------------------------------------------------
-- BLOCK CARD
--------------------------------------------------

local function blockCard(data)

    local account =
        accounts[data.accountId]

    if not account then

        return {
            success = false,
            error =
                "ACCOUNT_NOT_FOUND"
        }
    end

    account.status =
        "BLOCKED"

    saveData()

    return {
        success = true
    }
end

--------------------------------------------------
-- UNBLOCK CARD
--------------------------------------------------

local function unblockCard(data)

    local account =
        accounts[data.accountId]

    if not account then

        return {
            success = false,
            error =
                "ACCOUNT_NOT_FOUND"
        }
    end

    account.status =
        "ACTIVE"

    saveData()

    return {
        success = true
    }
end

--------------------------------------------------
-- GET ACCOUNT
--------------------------------------------------

local function getAccountById(
    accountId
)

    local account =
        accounts[accountId]

    if not account then

        return {
            success = false,
            error =
                "ACCOUNT_NOT_FOUND"
        }
    end

    return {

        success = true,

        account = {

            id =
                account.id,

            username =
                account.username,

            firstName =
                account.firstName,

            lastName =
                account.lastName,

            balance =
                account.balance,

            status =
                account.status,

            createdDay =
                account.createdDay,

            createdTime =
                account.createdTime
        }
    }
end

--------------------------------------------------
-- REQUEST PROCESSOR
--------------------------------------------------

local function processRequest(
    request
)

    if type(request)
        ~= "table" then

        return {

            success = false,

            error =
                "INVALID_REQUEST"
        }
    end

    if request.action
        == "REGISTER" then

        return registerCard(request)

    elseif request.action
        == "BALANCE" then

        return getBalance(request)

    elseif request.action
        == "DEPOSIT" then

        return deposit(request)

    elseif request.action
        == "WITHDRAW" then

        return withdraw(request)

    elseif request.action
        == "REGISTER_MERCHANT" then

        return registerMerchant(request)

    elseif request.action
        == "PAYMENT" then

        return payment(request)

    elseif request.action
        == "HISTORY" then

        return getHistory(request)

    elseif request.action
        == "CHECK_CARD" then

        return checkCard(request)

    elseif request.action
        == "BLOCK_CARD" then

        return blockCard(request)

    elseif request.action
        == "UNBLOCK_CARD" then

        return unblockCard(request)

    elseif request.action
        == "GET_ACCOUNT" then

        return getAccountById(
            request.accountId
        )
    end

    return {

        success = false,

        error =
            "UNKNOWN_REQUEST"
    }
end

--------------------------------------------------
-- NETWORK SERVER
--------------------------------------------------

local function networkLoop()

    while true do

        local event,
            side,
            channel,
            replyChannel,
            message =
            os.pullEvent(
                "modem_message"
            )

        if channel == PORT then

            if type(message)
                == "table" then

                local response =
                    processRequest(
                        message
                    )

                modem.transmit(

                    replyChannel,

                    PORT,

                    response
                )
            end
        end
    end
end

--------------------------------------------------
-- BANK UI
--------------------------------------------------

local function clear()

    term.clear()
    term.setCursorPos(
        1,
        1
    )
end

--------------------------------------------------

local function input(text)

    write(text)

    return read()
end

--------------------------------------------------

local function pause()

    print()
    print("Press ENTER...")

    read()
end

--------------------------------------------------
-- CREATE ACCOUNT
--------------------------------------------------

local function createAccount()

    clear()

    print("================================")
    print("        CREATE BANK ACCOUNT     ")
    print("================================")
    print()

    local username =
        input("Login: ")

    local password =
        input("Password: ")

    local firstName =
        input("First name: ")

    local lastName =
        input("Last name: ")

    if username == ""
        or password == "" then

        print()
        print(
            "Login and password are required."
        )

        pause()

        return
    end

    local response =
        registerCard({

            username =
                username,

            passwordHash =
                hash(password),

            firstName =
                firstName,

            lastName =
                lastName
        })

    print()

    if response.success then

        print("ACCOUNT CREATED")
        print()

        print(
            "Account number:"
        )

        print(
            response.accountId
        )

        print()

        print("Customer:")

        print(
            firstName
            .. " "
            .. lastName
        )

    else

        print("ERROR:")

        print(
            response.error
        )
    end

    pause()
end

--------------------------------------------------
-- DEPOSIT USING INSERTED CARD
--------------------------------------------------

local function bankDeposit()

    clear()

    print("================================")
    print("          DEPOSIT MONEY         ")
    print("================================")
    print()

    local account,
        errorCode =
        getInsertedAccount()

    if not account then

        print(
            "NO VALID BANK CARD"
        )

        print()

        if errorCode
            == "NO_CARD" then

            print(
                "Please insert the customer's"
            )

            print(
                "bank card into the disk drive."
            )

        elseif errorCode
            == "INVALID_CARD" then

            print(
                "The inserted card is invalid."
            )

        elseif errorCode
            == "ACCOUNT_NOT_FOUND" then

            print(
                "The card's account does not exist."
            )

        else

            print(
                "Could not identify card."
            )
        end

        pause()

        return
    end

    if account.status
        ~= "ACTIVE" then

        print(
            "CARD IS BLOCKED"
        )

        pause()

        return
    end

    print("Customer:")

    print(
        account.firstName
        .. " "
        .. account.lastName
    )

    print()

    print("Account:")
    print(
        account.id
    )

    print()

    print("Current balance: $"
        .. string.format(
            "%.2f",
            account.balance
        ))

    print()

    local amount =
        tonumber(
            input(
                "Amount to deposit: $"
            )
        )

    if not amount
        or amount <= 0 then

        print()
        print("INVALID AMOUNT")

        pause()

        return
    end

    --------------------------------------------------
    -- CHECK CARD AGAIN
    --------------------------------------------------

    if not fs.exists(
        "/disk/card.dat"
    ) then

        print()
        print("CARD REMOVED")

        print(
            "Operation cancelled."
        )

        pause()

        return
    end

    --------------------------------------------------
    -- DEPOSIT
    --------------------------------------------------

    account.balance =
        account.balance + amount

    addTransaction(

        account.id,

        "DEPOSIT",

        amount,

        "BANK",

        "Cash deposit"
    )

    saveData()

    print()

    print("================================")
    print("       DEPOSIT SUCCESSFUL       ")
    print("================================")
    print()

    print("Customer:")

    print(
        account.firstName
        .. " "
        .. account.lastName
    )

    print()

    print(
        "Added: $"
        .. string.format(
            "%.2f",
            amount
        )
    )

    print()

    print(
        "New balance: $"
        .. string.format(
            "%.2f",
            account.balance
        )
    )

    pause()
end

--------------------------------------------------
-- WITHDRAW USING INSERTED CARD
--------------------------------------------------

local function bankWithdraw()

    clear()

    print("================================")
    print("          WITHDRAW MONEY        ")
    print("================================")
    print()

    local account,
        errorCode =
        getInsertedAccount()

    if not account then

        print(
            "NO VALID BANK CARD"
        )

        print()

        if errorCode
            == "NO_CARD" then

            print(
                "Please insert the customer's"
            )

            print(
                "bank card into the disk drive."
            )

        elseif errorCode
            == "INVALID_CARD" then

            print(
                "The inserted card is invalid."
            )

        elseif errorCode
            == "ACCOUNT_NOT_FOUND" then

            print(
                "The card's account does not exist."
            )

        else

            print(
                "Could not identify card."
            )
        end

        pause()

        return
    end

    if account.status
        ~= "ACTIVE" then

        print(
            "CARD IS BLOCKED"
        )

        pause()

        return
    end

    print("Customer:")

    print(
        account.firstName
        .. " "
        .. account.lastName
    )

    print()

    print("Account:")
    print(
        account.id
    )

    print()

    print("Current balance: $"
        .. string.format(
            "%.2f",
            account.balance
        ))

    print()

    local amount =
        tonumber(
            input(
                "Amount to withdraw: $"
            )
        )

    if not amount
        or amount <= 0 then

        print()
        print("INVALID AMOUNT")

        pause()

        return
    end

    --------------------------------------------------
    -- CHECK BALANCE
    --------------------------------------------------

    if account.balance
        < amount then

        print()

        print("================================")
        print("       INSUFFICIENT FUNDS       ")
        print("================================")
        print()

        print(
            "Available: $"
            .. string.format(
                "%.2f",
                account.balance
            )
        )

        print(
            "Requested: $"
            .. string.format(
                "%.2f",
                amount
            )
        )

        pause()

        return
    end

    --------------------------------------------------
    -- CHECK CARD AGAIN
    --------------------------------------------------

    if not fs.exists(
        "/disk/card.dat"
    ) then

        print()
        print("CARD REMOVED")

        print(
            "Operation cancelled."
        )

        pause()

        return
    end

    --------------------------------------------------
    -- WITHDRAW
    --------------------------------------------------

    account.balance =
        account.balance - amount

    addTransaction(

        account.id,

        "WITHDRAW",

        -amount,

        "BANK",

        "Cash withdrawal"
    )

    saveData()

    print()

    print("================================")
    print("      WITHDRAWAL SUCCESSFUL     ")
    print("================================")
    print()

    print("Customer:")

    print(
        account.firstName
        .. " "
        .. account.lastName
    )

    print()

    print(
        "Withdrawn: $"
        .. string.format(
            "%.2f",
            amount
        )
    )

    print()

    print(
        "New balance: $"
        .. string.format(
            "%.2f",
            account.balance
        )
    )

    pause()
end

--------------------------------------------------
-- ACCOUNT INFORMATION
--------------------------------------------------

local function bankAccount()

    clear()

    print("================================")
    print("        ACCOUNT INFORMATION     ")
    print("================================")
    print()

    local accountId =
        input(
            "Account number: "
        )

    local result =
        getAccountById(
            accountId
        )

    print()

    if result.success then

        local account =
            result.account

        print(
            "Account: "
            .. account.id
        )

        print()

        print(
            "Customer: "
            .. account.firstName
            .. " "
            .. account.lastName
        )

        print()

        print(
            "Login: "
            .. account.username
        )

        print()

        print(
            "Balance: $"
            .. string.format(
                "%.2f",
                account.balance
            )
        )

        print()

        print(
            "Status: "
            .. account.status
        )

    else

        print("ERROR:")

        print(
            result.error
        )
    end

    pause()
end

--------------------------------------------------
-- TRANSACTION HISTORY
--------------------------------------------------

local function bankHistory()

    clear()

    print("================================")
    print("        TRANSACTION HISTORY     ")
    print("================================")
    print()

    local accountId =
        input(
            "Account number: "
        )

    local account =
        accounts[accountId]

    if not account then

        print()

        print(
            "Account not found."
        )

        pause()

        return
    end

    print()

    print(
        "Customer: "
        .. account.firstName
        .. " "
        .. account.lastName
    )

    print()

    local found = false
    local shown = 0

    for i = #transactions, 1, -1 do

        local tx =
            transactions[i]

        if tx.accountId
            == accountId then

            found = true
            shown = shown + 1

            print(
                "--------------------------------"
            )

            print(
                tx.id
            )

            local sign = ""

            if tx.amount > 0 then
                sign = "+"
            end

            print(
                tx.type
                .. " "
                .. sign
                .. string.format(
                    "%.2f",
                    tx.amount
                )
                .. "$"
            )

            if tx.merchant then

                print(
                    "Merchant: "
                    .. tx.merchant
                )

            elseif tx.description
                and tx.description ~= "" then

                print(
                    tx.description
                )
            end

            if tx.terminalId then

                print(
                    "Terminal: "
                    .. tx.terminalId
                )
            end

            print(
                "Day "
                .. tx.day
                .. " | "
                .. textutils.formatTime(
                    tx.time,
                    false
                )
            )

            if shown >= 20 then
                break
            end
        end
    end

    print(
        "--------------------------------"
    )

    if not found then

        print(
            "No transactions found."
        )
    end

    pause()
end

--------------------------------------------------
-- BLOCK CARD
--------------------------------------------------

local function bankBlockCard()

    clear()

    print("================================")
    print("           BLOCK CARD           ")
    print("================================")
    print()

    local accountId =
        input(
            "Account number: "
        )

    local response =
        blockCard({

            accountId =
                accountId
        })

    print()

    if response.success then

        print(
            "CARD BLOCKED"
        )

    else

        print(
            "ERROR:"
        )

        print(
            response.error
        )
    end

    pause()
end

--------------------------------------------------
-- UNBLOCK CARD
--------------------------------------------------

local function bankUnblockCard()

    clear()

    print("================================")
    print("          UNBLOCK CARD          ")
    print("================================")
    print()

    local accountId =
        input(
            "Account number: "
        )

    local response =
        unblockCard({

            accountId =
                accountId
        })

    print()

    if response.success then

        print(
            "CARD ACTIVATED"
        )

    else

        print(
            "ERROR:"
        )

        print(
            response.error
        )
    end

    pause()
end

--------------------------------------------------
-- REGISTERED TERMINALS
--------------------------------------------------

local function showTerminals()

    clear()

    print("================================")
    print("        REGISTERED TERMINALS    ")
    print("================================")
    print()

    local found = false

    for id, merchant
        in pairs(merchants) do

        found = true

        print(
            "Terminal: "
            .. id
        )

        print(
            "Store: "
            .. merchant.storeName
        )

        print(
            "Status: "
            .. merchant.status
        )

        print(
            "--------------------------------"
        )
    end

    if not found then

        print(
            "No terminals registered."
        )
    end

    pause()
end

--------------------------------------------------
-- SERVER INFORMATION
--------------------------------------------------

local function serverInfo()

    clear()

    print("================================")
    print("         BANK SERVER INFO       ")
    print("================================")
    print()

    print(
        "Status: ONLINE"
    )

    print()

    print(
        "Network port: "
        .. PORT
    )

    print()

    print(
        "Accounts: "
        .. countAccounts()
    )

    print(
        "Transactions: "
        .. #transactions
    )

    print(
        "Terminals: "
        .. countMerchants()
    )

    print()

    print(
        "Database: ONLINE"
    )

    pause()
end

--------------------------------------------------
-- BANK MENU
--------------------------------------------------

local function bankMenu()

    while true do

        clear()

        print("================================")
        print("          CENTRAL BANK          ")
        print("================================")
        print()

        print(
            "SERVER: ONLINE"
        )

        print(
            "Accounts: "
            .. countAccounts()
        )

        print(
            "Terminals: "
            .. countMerchants()
        )

        print()

        print("1. Create bank account")
        print("2. Deposit money")
        print("3. Withdraw money")
        print("4. Account information")
        print("5. Transaction history")
        print("6. Block card")
        print("7. Unblock card")
        print("8. Registered terminals")
        print("9. Server information")
        print("0. Exit menu")

        print()

        local choice =
            input("> ")

        if choice == "1" then

            createAccount()

        elseif choice == "2" then

            bankDeposit()

        elseif choice == "3" then

            bankWithdraw()

        elseif choice == "4" then

            bankAccount()

        elseif choice == "5" then

            bankHistory()

        elseif choice == "6" then

            bankBlockCard()

        elseif choice == "7" then

            bankUnblockCard()

        elseif choice == "8" then

            showTerminals()

        elseif choice == "9" then

            serverInfo()

        elseif choice == "0" then

            clear()

            print(
                "Bank network remains ONLINE."
            )

            sleep(1)
        end
    end
end

--------------------------------------------------
-- START SERVER
--------------------------------------------------

loadData()

clear()

print("================================")
print("       CENTRAL BANK SERVER      ")
print("================================")
print()

print(
    "Loading bank database..."
)

sleep(1)

print()

print(
    "Accounts: "
    .. countAccounts()
)

print(
    "Transactions: "
    .. #transactions
)

print(
    "Registered terminals: "
    .. countMerchants()
)

print()

print(
    "Network port: "
    .. PORT
)

print()

print(
    "BANK SERVER ONLINE"
)

sleep(2)

--------------------------------------------------
-- SERVER + BANK MENU
--------------------------------------------------

parallel.waitForAll(

    networkLoop,

    bankMenu
)
