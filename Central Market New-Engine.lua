script_name("Central Market")
script_version("2.1")
script_author("By Edward")

require 'lib.moonloader'
local ffi = require 'ffi'
local lfs = require 'lfs'
local androidEnvUtil = require('android.jnienv-util')
local CM
local cjson = require 'cjson'
local encoding = require 'encoding'
encoding.default = 'CP1251'
local u8 = encoding.UTF8

local imgui = require 'mimgui'
local fa = require 'fAwesome6'
local raknet = require 'lib.samp.raknet'
local events = require 'lib.samp.events'
local getTplBuf, getTplDelayBuf, applyTplVars, stripColorTags,
      normalizeItemLabel, writeJsonToDisk, readJsonFromDisk, sendDialogReplyDelayed,
      watchShopProximity, stopBuyingScan, finishBuyingScan, processBuyingPage,
      parseMobileCEF, finishInventoryScan, startInventoryScan, sendMobileCEFClick, sendMobileCEFClose, sendMobileCEFPacket,
      processSellingCoroutine, formatCash, toLowerRu, renderSourceCard,
      renderTargetCard, DrawAccentButton

local menu_open = imgui.new.bool(false)
local buy_config_modal_open = imgui.new.bool(false)
local menu_alpha = 0.0
local last_ui_scale = 1.0

function animateMenuFade(target_open)
    local start_alpha = menu_alpha
    local start_time = CM.now()
    local duration = 0.22
    lua_thread.create(function()
        while true do
            wait(0)
            local t = (CM.now() - start_time) / duration
            if t < 0 then t = 0 end
            if t > 1 then t = 1 end
            local target_alpha = target_open and 1.0 or 0.0
            menu_alpha = start_alpha + (target_alpha - start_alpha) * t
            if t >= 1 then break end
        end
        menu_alpha = target_open and 1.0 or 0.0
    end)
end
local drag_scroll = { left_down = false, left_y = 0, right_down = false, right_y = 0, settings_down = false, settings_y = 0 }
local current_tab = 1

local LocalNickname = nil

local RunState = {
    auto_pr = { global_cooldown = 0, last_vr_time = 0, pending_vr_response = false },
    buying_scan = { active = false, stage = nil, current_page = 1, all_items = {}, current_dialog_id = nil },
    inventory_scan = { 
        active = false, stage = "", has_received_data = false, last_packet_time = 0, current_dialog_id = nil
    },
    selling = {
        active = false, stage = "", current_idx = 1, total = 0, current_item = nil, available_items = {}, last_packet_time = 0
    },
    buying = {
        active = false, stage = "", current_idx = 1, total = 0, current_item = nil
    }
}

local tpl_bufs = {}
local tpl_delay_bufs = {}

local QUALITY_TAGS = {
    "Улучшение оружия", "Унив. тюнинг", "Виз. тюнинг", "Тех. тюнинг", "Авто. номер",
    "Аксессуар", "Сертификат", "Приманка", "Саженец", "Улучшение",
    "Винила", "Объект", "Одежда", "Телефон", "Урожай", "Чертёж",
    "Предмет", "Актер", "Ларец", "Рыба", "Семя", "Туша", "Шкура", "Ящик"
}

local filter_buf_sell = ffi.new('char[128]')
local filter_buf_buy = ffi.new('char[128]')
local target_filter_sell = ffi.new('char[128]')
local target_filter_buy = ffi.new('char[128]')
local qty_bufs_sell = {}
local qty_bufs_buy = {}
local cost_bufs_sell = {}
local cost_bufs_buy = {}

local edit_modal = {
    active = false,
    item = nil,
    index = nil,
    is_sell = false,
    target_table = nil,
    buf_price = ffi.new('char[32]'),
    buf_amount = ffi.new('char[32]')
}

local swipe_state = {
    start_pos = imgui.ImVec2(0, 0),
    is_dragging = false,
    col = 0,
    threshold = 10.0
}

local list_cache_sell = { query = nil, items = {} }
local list_cache_buy = { query = nil, items = {} }

local open_cef_list = {}
local prev_menu_open = false

local ROOT_DIR = getWorkingDirectory() .. '/CentralMarket/'
local FILE_INVENTORY = ROOT_DIR .. 'cm_inventory.json'
local FILE_CATALOG = ROOT_DIR .. 'cm_buyable.json'
local FILE_NAMES = ROOT_DIR .. 'data/cm_items_db.json'
local FILE_CFG_SELL = ROOT_DIR .. 'cm_config_sell.json'
local FILE_CFG_BUY = ROOT_DIR .. 'cm_config_buy.json'
local FILE_SETTINGS = ROOT_DIR .. 'cm_settings.json'
local FILE_BUY_PROFILES = ROOT_DIR .. 'cm_buy_profiles.json'

local Prefs = {
    auto_name = true,
    shop_name = "By Edward",
    auto_pr = { active = false, items = {} },
    dialog_delay = 150,  
    cef_delay = 250,
    show_float_button = true,
    float_btn_always_visible = false,
    float_btn_x = 0.012,
    float_btn_y = 0.40,
    win_w = 92,
    win_h = 88,
    font_pct = 100,
    fmt_head = "",
    fmt_cmd = 0,
    fmt_lenw = 2,
    fmt_tail = "",
    ev_click = 2
}

local FLOAT_BTN_DEFAULT_X = 0.012
local FLOAT_BTN_DEFAULT_Y = 0.40
local FLOAT_BTN_W = 250.0
local FLOAT_BTN_H = 70.0

local Palette = {
    bg_main          = imgui.ImVec4(0.045, 0.060, 0.080, 1.00),
    bg_secondary     = imgui.ImVec4(0.090, 0.115, 0.145, 1.00),
    bg_tertiary      = imgui.ImVec4(0.12, 0.15, 0.19, 1.00),
    accent_primary   = imgui.ImVec4(0.00, 0.85, 0.75, 1.00),
    accent_success   = imgui.ImVec4(0.00, 0.85, 0.75, 1.00),
    accent_danger    = imgui.ImVec4(0.90, 0.10, 0.10, 1.00),
    text_primary     = imgui.ImVec4(1.00, 1.00, 1.00, 1.00),
    text_secondary   = imgui.ImVec4(0.62, 0.68, 0.74, 1.00),
    border           = imgui.ImVec4(1.00, 1.00, 1.00, 0.10)
}

local fnt_main = nil
local fnt_icons = nil
local fnt_icons_lg = nil

local stock_items = {}
local catalog_items = {}
local name_lookup = {}

function readJsonFromDisk(path)
    local f = io.open(path, "r")
    if f then
        local str = f:read("*a")
        f:close()
        local ok, res = pcall(cjson.decode, str)
        return ok and res or {}
    end
    return {}
end

local sell_cfg = readJsonFromDisk(FILE_CFG_SELL)
local buy_cfg = readJsonFromDisk(FILE_CFG_BUY)
local buy_profiles = readJsonFromDisk(FILE_BUY_PROFILES)
local selected_buy_profile = nil
local buy_profile_name_buf = ffi.new('char[64]')

local loaded_sets = readJsonFromDisk(FILE_SETTINGS)
Prefs.auto_name = true
Prefs.shop_name = "By Edward"
if loaded_sets.auto_pr then Prefs.auto_pr = loaded_sets.auto_pr end
if loaded_sets.dialog_delay then Prefs.dialog_delay = tonumber(loaded_sets.dialog_delay) or Prefs.dialog_delay end
do
local savedDelay=tonumber(loaded_sets.cef_delay)
if savedDelay and (savedDelay~=1200 or loaded_sets.cef_spacing_v2) then Prefs.cef_delay=savedDelay end
Prefs.cef_spacing_v2=true
end
if loaded_sets.show_float_button ~= nil then Prefs.show_float_button = loaded_sets.show_float_button end
if loaded_sets.float_btn_always_visible ~= nil then Prefs.float_btn_always_visible = loaded_sets.float_btn_always_visible end
if loaded_sets.float_btn_x then Prefs.float_btn_x = tonumber(loaded_sets.float_btn_x) or Prefs.float_btn_x end
if loaded_sets.float_btn_y then Prefs.float_btn_y = tonumber(loaded_sets.float_btn_y) or Prefs.float_btn_y end
for _, k in ipairs({ "win_w", "win_h", "font_pct", "fmt_head", "fmt_cmd", "fmt_lenw", "fmt_tail", "ev_click" }) do
    if loaded_sets[k] ~= nil then Prefs[k] = loaded_sets[k] end
end
Prefs.win_w    = math.max(50, math.min(100, math.floor(tonumber(Prefs.win_w) or 92)))
Prefs.win_h    = math.max(50, math.min(100, math.floor(tonumber(Prefs.win_h) or 88)))
Prefs.font_pct = math.max(70, math.min(140, math.floor(tonumber(Prefs.font_pct) or 100)))

local b_auto_name = imgui.new.bool(Prefs.auto_name)
local buf_shop_name = ffi.new('char[64]', Prefs.shop_name)
local i_dialog_delay = imgui.new.int(Prefs.dialog_delay)
local i_cef_delay = imgui.new.int(Prefs.cef_delay)
local SZ = { w = imgui.new.int(Prefs.win_w), h = imgui.new.int(Prefs.win_h), f = imgui.new.int(Prefs.font_pct), drag = {} }
function SZ.slider(title, id, ref, vmin, vmax, fmt, key)
    imgui.TextColored(Palette.text_secondary, title)
    imgui.PushItemWidth(520)
    imgui.SliderInt(id, ref, vmin, vmax, fmt)
    imgui.PopItemWidth()
    local active = imgui.IsItemActive()
    if SZ.drag[key] and not active then
        Prefs[key] = ref[0]
        writeJsonToDisk(FILE_SETTINGS, Prefs)
    end
    SZ.drag[key] = active
    imgui.Spacing()
end
local b_show_float_button = imgui.new.bool(Prefs.show_float_button)
local b_float_always_visible = imgui.new.bool(Prefs.float_btn_always_visible)
local b_float_btn_move_mode = imgui.new.bool(false)

-- Rodina item catalog: Q = quality label, S = stack count, N = single item.
local labelKinds={}
for kind,first,last in ([[
S1:5 N6:6 S7:14 Q15:15 S16:22 N23:24 S25:25 N26:26 S27:27 Q28:102 N103:103 Q104:104
S105:114 N115:132 S133:156 N157:162 S163:166 N167:167 S168:168 N169:169 S170:172 N173:175 S176:183 Q184:188
N189:194 S195:195 N196:196 S197:197 N198:198 S199:212 Q213:220 Q222:232 S233:233 N234:620 S621:628 Q629:636
N637:640 S641:644 N645:646 S647:647 N648:650 S651:660 Q661:673 S674:675 Q676:676 N677:677 S678:679 N680:686
S687:687 N688:689 Q690:690 N691:692 S693:693 N694:712 Q713:715 N716:716 Q717:761 N762:762 S763:793 Q794:794
N795:805 Q806:806 S807:807 Q808:809 N810:810 Q811:815 S816:821 N822:822 S823:823 N824:959 S960:964 Q965:981
S982:986 Q987:991 N992:1014 S1015:1024 Q1025:1029 N1030:1088 S1089:1089 N1090:1112 Q1113:1116 S1117:1160 Q1161:1207 N1208:1208
S1209:1212 Q1213:1221 S1222:1230 Q1231:1254 N1256:1261 Q1262:1264 N1265:1266 S1267:1267 N1268:1268 S1269:1273 Q1274:1287 N1288:2567
N2584:2633 Q2634:2649 N2650:2653 Q2654:2683 N2684:2686 S2687:2695 N2696:2697 S2698:2700 Q2701:2703 S2704:2706 S2708:2713 N2714:3025
S3026:3069 N3070:3071 S3072:3080 Q3081:3090 S3091:3091 Q3092:3095 N3096:3097 Q3098:3098 S3099:3099 N3100:3106 S3107:3123 N3124:3125
Q3126:3126 S3127:3127 N3128:3143 S3144:3147 Q3148:3203 S3204:3205 N3206:3206 S3207:3208 Q3209:3211 S3212:3217 Q3218:3227 N3228:3228
Q3229:3397 S3398:3402 Q3403:3516 S3517:3518 N3519:3524 S3525:3533 Q3534:3577 S3578:3578 Q3579:3611 N3612:3659 S3660:3660 N3661:4015
Q4016:4017 S4018:4054 N4055:4056 Q4057:4068 N4069:4112 S4113:4113 N4114:4131 S4132:4146 Q4147:4147 N4148:4155 Q4156:4173 S4174:4175
Q4176:4186 S4187:4187 N4188:4223 S4224:4252 N4253:4308 Q4309:4331 N4332:4332 S4333:4351 N4352:4352 S4353:4356 N4357:4360 S4361:4365
N4366:4366 Q4367:4401 S4402:4405 N4406:4424 Q4425:4439 N4440:4440 N4445:4452 N4457:4490 N4496:4525 N4531:4540 N4546:4605 N4611:4615
N4626:4630 N4641:4645 N4666:4680 Q4681:4684 N4685:4697 Q4698:4698 N4699:4699 Q4700:4700 N4701:4709 Q4710:4743 S4744:4747 N4748:4749
S4750:4750 N4751:4770 Q4771:4782 N4783:4783 N4785:4789 Q4793:4793 S4794:4797 N4798:4798 S4799:4799 N4800:4802 Q4803:4829 S4830:4830
Q4831:4834 N4835:4838 Q4839:4858 Q4860:4867 S4868:4873 N4874:4881 S4882:4883 N4884:4900 Q4901:4925 N4926:4943 Q4944:4962 N4963:4963
S4964:4964 N4965:4986 Q4987:5016 N5017:5028 Q5029:5050 S5051:5052 N5056:5062 Q5063:5068 N5069:5086 S5087:5088 Q5089:5130 N5131:5131
Q5132:5204 S5205:5205 N5206:5238 S5239:5245 N5246:5249 S5250:5256 N5257:5278 S5279:5320 Q5321:5424 S5425:5426 N5427:5427 Q5428:5438
N5439:5443 S5444:5444 N5445:5479 S5480:5494 Q5495:5514 N5515:5515 S5516:5518 Q5519:5541 N5542:5580 S5581:5590 N5591:5592 S5593:5593
N5594:5594 Q5595:5643 S5644:5667 N5668:5668 Q5669:5672 N5673:5675 S5676:5685 N5686:5696 S5697:5697 N5698:5710 S5711:5712 N5713:5752
S5753:5756 N5757:5763 Q5764:5764 N5765:5788 Q5789:5818 S5819:5823 N5824:5825 S5826:5826 N5827:5842 Q5843:5877 S5878:5878 Q5879:5920
N5921:5933 S5934:5935 N5936:5943 S5944:5961 N5962:5963 Q5964:5992 N5993:6048 S6049:6049 Q6050:6051 S6052:6052 Q6053:6111 N6112:6112
Q6113:6115 N6116:6116 Q6117:6118 S6119:6119 Q6120:6122 S6123:6123 N6124:6156 S6157:6160 Q6161:6162 S6163:6168 Q6169:6186 S6187:6187
N6188:6203 Q6204:6211 S6212:6218 N6219:6221 Q6222:6223 S6224:6224 N6225:6227 Q6228:6234 N6235:6242 S6243:6250 N6251:6270 S6271:6272
N6273:6273 S6274:6274 N6275:6275 S6276:6277 N6278:6278 S6279:6282 Q6283:6283 N6284:6284 Q6285:6317 N6318:6347 S6348:6349 N6350:6355
S6356:6372 N6373:6373 Q6374:6377 N6378:6378 S6379:6381 N6382:6411 S6412:6412 N6413:6413 S6414:6414 Q6415:6461 S6462:6462 N6463:6474
Q6475:6475 S6476:6495 N6496:6529 S6530:6533 N6534:6544 S6545:6547 N6548:6549 S6550:6554 N6555:6558 Q6559:6559 S6560:6560 N6561:6687
S6688:6689 N6690:6715 S6716:6742 Q6743:6749 N6750:6806 Q6807:6867 S6868:6868 N6869:6886 S6887:6888 N6889:6891 Q6892:6892 S6893:6893
N6894:6894 Q6895:6920 N6921:6937 Q6938:6940 S6941:6960 N6961:6980 S6981:6986 N6987:6993 Q6994:6994 S6995:6999 N7000:7001 S7002:7002
Q7003:7009 N7010:7012 Q7013:7013 S7014:7016 N7017:7071 S7072:7083 N7084:7110 Q7111:7167 S7168:7170 N7171:7189 S7190:7192 N7193:7193
S7194:7194 N7195:7214 S7215:7215 N7216:7218 S7219:7221 N7222:7226 S7227:7240 Q7241:7241 N7242:7242 S7243:7250 Q7251:7251 N7252:7253
S7254:7255 N7256:7267 Q7268:7271 N7272:7291 Q7292:7316 S7317:7325 N7326:7342 S7343:7343 N7344:7345 S7346:7347 N7348:7351 S7352:7355
N7356:7357 S7358:7359 N7360:7372 S7373:7387 N7388:7411 Q7412:7413 N7414:7415 S7416:7416 N7417:7425 S7426:7426 N7427:7431 S7432:7434
N7435:7436 S7437:7437 N7438:7438 S7439:7442 Q7443:7508 S7509:7511 Q7512:7513 N7514:7528 Q7529:7530 N7531:7537 Q7538:7603 N7604:7625
S7626:7632 N7633:7665 S7666:7668 N7669:7670 S7671:7671 N7672:7673 S7674:7674 Q7675:7675 S7676:7676 N7677:7677 S7678:7682 N7683:7683
S7684:7685 Q7686:7751 N7752:7773 Q7774:7785 S7786:7789 N7790:7790 S7791:7791 N7792:7800 Q7801:7801 N7802:7803 S7804:7804 Q7805:7805
S7806:7806 N7807:7814 Q7815:7815 S7816:7819 N7820:7820 S7821:7823 N7824:7825 Q7826:7826 N7827:7829 S7830:7842 N7843:7845 S7846:7847
N7848:7851 S7852:7853 N7854:7864 S7865:7867 N7868:7879 S7880:7880 N7881:7882 S7883:7883 Q7884:7885 S7886:7886 N7887:7888 S7889:7889
N7890:7891 S7892:7894 N7895:7895 S7896:7897 N7898:7898 Q7899:7899 S7900:7907 N7908:7913 S7914:7914 N7915:7916 S7917:7917 Q7918:7918
N7919:7919 Q7920:7925 N7926:7926 Q7927:7927 N7928:7933 S7934:7939 N7940:7964 S7965:7968 Q7969:8001 N8002:8018 Q8019:8022 N8023:8024
S8025:8038 N8039:8039 S8040:8044 N8045:8047 S8048:8048 N8049:8049 S8050:8050 N8051:8052 S8053:8058 N8059:8059 S8060:8067 N8118:8123
N8125:8126 Q8127:8153 S8154:8154 Q8155:8181 Q8185:8187 S8188:8188 Q8189:8198 N8199:8218 S8219:8219 N8220:8220 S8221:8227 N8228:8230
S8231:8231 N8232:8232 S8233:8233 N8234:8234 S8235:8235 N8236:8236 S8237:8237 N8238:8238 S8239:8242 N8243:8251 S8252:8252 N8253:8264
Q8265:8284 N8285:8295 S8296:8304 Q8305:8308 N8309:8309 Q8310:8312 N8313:8313 Q8314:8316 N8317:8317 Q8318:8320 N8321:8336 S8337:8337
N8338:8357 S8358:8359 N8360:8360 S8361:8362 N8363:8365 Q8366:8369 N8370:8370 Q8371:8372 S8373:8373 N8374:8374 Q8375:8375 S8376:8376
N8377:8377 S8378:8379 N8380:8397 S8398:8429 N8430:8442 S8443:8443 N8444:8450 S8451:8465 N8466:8470 S8471:8476 N8477:8478 S8479:8479
N8480:8497 S8498:8501 Q8502:8505 S8506:8522 S8524:8524 N8525:8527 S8528:8530 N8531:8535 S8536:8537 N8538:8538 S8539:8539 Q8540:8540
N8541:8572 Q8573:8662 N8663:8665 Q8666:8674 N8675:8684 Q8685:8689 N8690:8696 Q8697:8747 N8748:8754 N8756:8764 N8766:8773 N8775:8785
N8787:8797 N8799:8809 S8810:8812 N8813:8814 Q8816:8822 N8823:8827 S8828:8829 N8831:8847 S8848:8855 N8856:8859 Q8860:8861 N8862:8862
]]):gmatch('([QSN])(%d+):(%d+)')do
    for id=tonumber(first),tonumber(last)do labelKinds[id]=kind end
end
local function labelKind(id,accessory)
    id=tonumber(id)
    if labelKinds[id]then return labelKinds[id]end
    local meta=CM and CM.meta and CM.meta[id]
    if meta and meta.kind==4 then return 'N'end
    if accessory or (meta and (meta.accessory or meta.kind==3)) then return 'Q' end
    if meta and meta.stack and meta.stack>1 then return 'S' end
    if meta and (meta.stack==1 or meta.kind==4)then return 'N'end
end
local function classifyLabel(row,serverQuality)
    local kind=labelKind(row.id or row.model_id,row.accessory)
    local label=tostring(row.label or row.dom_text or ''):gsub('%s','')
    if label:match('^%d%d?%d?[.,]%d%d%d$')then label=label:gsub('[.,]','')end
    local number=label:match('^%d+$') and tonumber(label)
    local quality=tonumber(serverQuality)
    if not quality or quality<0 then quality=tonumber(row.quality) end
    if kind=='Q' or kind=='N' then
        row.amount=1;row.max_amount=1
        if kind=='Q' and number and (not quality or quality<0)then quality=number end
        row.source=kind=='Q' and 'dom_quality' or 'dom_single'
    elseif number and number>0 and (kind=='S' or not quality)then
        row.amount=number;row.max_amount=number;row.source='dom_count'
        if kind=='S' and row.amount_source=='dom_single' and row.accessory and quality==number then quality=nil end
    end
    row.quality=quality
end
stock_items = readJsonFromDisk(FILE_INVENTORY)
for _,it in ipairs(stock_items or {})do
    classifyLabel(it)
    if it.source then it.amount_source=it.source;it.source=nil end
end
catalog_items = readJsonFromDisk(FILE_CATALOG)
local raw_names = readJsonFromDisk(FILE_NAMES)
if raw_names then
    for k, v in pairs(raw_names) do
        name_lookup[tostring(k)] = type(v) == "table" and v.n or v
    end
end


local function sampAddChatMessage(message)
    local body=stripColorTags(message):gsub('^|%s*Central Market%s*',''):gsub('%s*By Edward$','')
    body=body:gsub('(%d+ секунд)','{C0C0C0}%1{FFFFFF}'):gsub('/cm','{C0C0C0}/cm{FFFFFF}')
    _G.sampAddChatMessage('{FF0000}| {FFFFFF}Central Market '..body..' {FF0000}By {00FFFF}Edward',-1)
end
function events.onShowDialog(id, style, title, b1, b2, text)
    local clean_title = stripColorTags(title)
    local clean_text = stripColorTags(text)

    if id == 8 and (clean_title:find("Название лавки") or clean_title:find("Название")) then
        if Prefs.auto_name and Prefs.shop_name ~= "" then
            lua_thread.create(function()
                wait(200)
                sampSendDialogResponse(id, 1, 0, u8:decode(Prefs.shop_name))
            end)
            return false
        end
    end

    if RunState.inventory_scan.active then
        if id == 731 or id == 1191 then
            if RunState.inventory_scan.stage == "settings" then
                local list_idx = -1
                local current_idx = 0
                for line in text:gmatch("[^\r\n]+") do
                    local c_line = stripColorTags(line):gsub("%s+", "")
                    if c_line:find("Настройкиинвентаря") then 
                        list_idx = (style == 5 and current_idx - 1) or current_idx 
                        break 
                    end
                    current_idx = current_idx + 1
                end
                if list_idx ~= -1 then
                    sampSendDialogResponse(id, 1, list_idx, "")
                end
            elseif RunState.inventory_scan.stage == "parsing" then
                sampSendDialogResponse(id, 0, 0, "")
            end
            return false
        end
        
        if id == 734 or id == 1190 then
            if RunState.inventory_scan.stage == "settings" then
                local list_idx = -1
                local current_idx = 0
                local is_enabled = false
                
                for line in text:gmatch("[^\r\n]+") do
                    local c_line = stripColorTags(line):gsub("%s+", "")
                    if c_line:find("Новыйинвентарь") or c_line:find("НовыйCEFинвентарь") then
                        list_idx = (style == 5 and current_idx - 1) or current_idx
                        if c_line:find("Включено") or c_line:find("Включен") then 
                            is_enabled = true 
                        end
                        break
                    end
                    current_idx = current_idx + 1
                end
                
                if list_idx ~= -1 then
                    if is_enabled then
                        sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Перезапуск CEF инвентаря...", -1)
                        sampSendDialogResponse(id, 1, list_idx, "")
                    else
                        sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Чтение пакетов инвентаря...", -1)
                        RunState.inventory_scan.stage = "parsing"
                        sampSendDialogResponse(id, 1, list_idx, "")
                    end
                end
            elseif RunState.inventory_scan.stage == "parsing" then
                sampSendDialogResponse(id, 0, 0, "")
            end
            return false
        end
    end

    if RunState.buying_scan.active then
        if RunState.buying_scan.stage == 'waiting_dialog' and (title:find("Управление лавкой") or title:find("Лавка") or id == 9) then
            RunState.buying_scan.stage = 'waiting_category_menu'
            local idx = style==5 and -1 or 0
            local target_idx = 1
            for line in text:gmatch("[^\r\n]+") do
                if stripColorTags(line):find("Выставить товар на скупку") then target_idx = idx break end
                idx = idx + 1
            end
            sampSendDialogResponse(id, 1, target_idx, "")
            return false
        end
        
        if RunState.buying_scan.stage == 'waiting_category_menu' and (title:find("Скупка:") or id == 10 or id == 801) then
            RunState.buying_scan.stage = 'waiting_full_list_menu'
            local idx = style==5 and -1 or 0
            local target_idx = 1
            for line in text:gmatch("[^\r\n]+") do
                if stripColorTags(line):find("Поиск по категориям") then target_idx = idx break end
                idx = idx + 1
            end
            sampSendDialogResponse(id, 1, target_idx, "")
            return false
        end
        
        if RunState.buying_scan.stage == 'waiting_full_list_menu' and (id == 911 or id == 802 or title:find("Категории для поиска") or text:find("Весь список")) then
            RunState.buying_scan.stage = 'processing_page'
            local idx = style==5 and -1 or 0
            local target_idx = -1
            for line in text:gmatch("[^\r\n]+") do
                if stripColorTags(line):find("Весь список") then target_idx = idx break end
                idx = idx + 1
            end
            if target_idx == -1 then target_idx = idx - 1 end
            sampSendDialogResponse(id, 1, target_idx, "")
            return false
        end
        
        if RunState.buying_scan.stage == 'processing_page' and (id == 10 or title:find("Скупка:") or title:find("Весь список") or title:find("Страница")) then
            processBuyingPage(text, id, style)
            return false
        end
        
        if RunState.buying_scan.stage == 'closing' then
            sampSendDialogResponse(id, 0, 0, "")
            if title:find("Управление лавкой") or title:find("Лавка") or id == 9 then
                RunState.buying_scan.active = false
                menu_open[0] = true
            end
            return false
        end
    end

    return CM.tradeDialogEvent(id,style,title,b1,b2,text)

end

local PK = {
    CEF = 220, SEND_TYPE = 63, GET_TYPE = 17, IFACE = 60, MAX_LEN = 32767,
    skipTry = { 2, 4, 3, 1, 5, 6 }, skip = nil,
    ev = tonumber(Prefs.ev_click) or 2,
    fmt = nil, ownSend = false,
    default = { head = { 60, 255, 255, 255, 255, 2, 0, 0, 0 }, cmdPos = 6, lenW = 2, tail = {} },
    mode = "none", count = { send = 0, recv = 0 }
}

do
    local function hexOf(t)
        local out = {}
        for i = 1, #t do out[i] = string.format("%02X", t[i]) end
        return table.concat(out, " ")
    end

    local function fromHex(str)
        local t = {}
        for h in tostring(str or ""):gmatch("%x%x") do t[#t + 1] = tonumber(h, 16) end
        return t
    end

    if type(Prefs.fmt_head) == "string" and Prefs.fmt_head ~= "" then
        local head = fromHex(Prefs.fmt_head)
        local pos = math.floor(tonumber(Prefs.fmt_cmd) or 0)
        if #head >= 2 and pos >= 2 and pos <= #head then
            PK.fmt = { head = head, cmdPos = pos, lenW = (tonumber(Prefs.fmt_lenw) == 4) and 4 or 2, tail = fromHex(Prefs.fmt_tail) }
        end
    end

    local function fmtKey(fmt)
        local head = {}
        for i, v in ipairs(fmt.head) do head[i] = (i == fmt.cmdPos) and 0 or v end
        return hexOf(head) .. "|" .. fmt.cmdPos .. "|" .. fmt.lenW .. "|" .. hexOf(fmt.tail)
    end

    local function saveFmt()
        Prefs.fmt_head = PK.fmt and hexOf(PK.fmt.head) or ""
        Prefs.fmt_cmd  = PK.fmt and PK.fmt.cmdPos or 0
        Prefs.fmt_lenw = PK.fmt and PK.fmt.lenW or 2
        Prefs.fmt_tail = PK.fmt and hexOf(PK.fmt.tail) or ""
        Prefs.ev_click = PK.ev
        writeJsonToDisk(FILE_SETTINGS, Prefs)
    end

    local function readAt(bs, skip)
        raknetBitStreamResetReadPointer(bs)
        raknetBitStreamIgnoreBits(bs, 16)
        local hdr = {}
        for i = 1, skip do hdr[i] = raknetBitStreamReadInt8(bs) % 256 end
        local length  = raknetBitStreamReadInt16(bs)
        local encoded = raknetBitStreamReadInt8(bs)

        if not length or not encoded then return nil end
        if length <= 0 or length > PK.MAX_LEN then return nil end
        if encoded < 0 or encoded > 8 then return nil end

        local unreadBytes = math.floor(raknetBitStreamGetNumberOfUnreadBits(bs) / 8)
        if unreadBytes <= 0 then return nil end

        local str
        if encoded ~= 0 then
            if unreadBytes < 2 then return nil end
            str = raknetBitStreamDecodeString(bs, length + encoded)
        else
            if unreadBytes < length then return nil end
            str = raknetBitStreamReadString(bs, length)
        end
        if type(str) ~= "string" or #str == 0 then return nil end
        local first = str:match("^%s*(.)")
        if first ~= "{" and first ~= "[" then return nil end
        return str, hdr[1], hdr[2]
    end

    local function readCefString(bs)
        raknetBitStreamResetReadPointer(bs)
        if raknetBitStreamGetNumberOfBitsUsed(bs) < 72 then return nil end
        raknetBitStreamReadInt8(bs)
        if raknetBitStreamReadInt8(bs) ~= 17 then return nil end
        raknetBitStreamIgnoreBits(bs, 32)
        local length = raknetBitStreamReadInt16(bs)
        local encoded = raknetBitStreamReadInt8(bs)
        if length <= 0 or length > PK.MAX_LEN or (encoded ~= 0 and encoded ~= 1) then return nil end
        if encoded == 1 then return raknetBitStreamDecodeString(bs, length + 1) end
        return raknetBitStreamReadString(bs, length)
    end
    PK.readString = readCefString

    local function readRaw(bs)
        local count = math.floor(raknetBitStreamGetNumberOfBitsUsed(bs) / 8)
        if count < 2 or count > 700 then return nil end
        raknetBitStreamResetReadPointer(bs)
        local raw = {}
        for i = 1, count do raw[i] = raknetBitStreamReadInt8(bs) % 256 end
        raknetBitStreamResetReadPointer(bs)
        return raw
    end

    local function learnFormat(raw)
        local n = #raw
        if n < 9 or raw[1] ~= PK.CEF or raw[2] ~= PK.SEND_TYPE then return false end
        for _, lenW in ipairs({ 2, 4 }) do
            for i = lenW + 4, n do
                if raw[i] == 0x7B then
                    local L = raw[i - lenW] + raw[i - lenW + 1] * 256
                    if lenW == 4 then L = L + raw[i - 2] * 65536 + raw[i - 1] * 16777216 end
                    if L >= 2 and i + L - 1 <= n and raw[i + L - 1] == 0x7D then
                        local head, tail = {}, {}
                        for k = 3, i - lenW - 1 do head[#head + 1] = raw[k] end
                        for k = i + L, n do tail[#tail + 1] = raw[k] end
                        if head[1] ~= PK.IFACE then return false end
                        local cmdPos
                        if #head == 9 and head[2] == 255 and head[3] == 255 and head[4] == 255 and head[5] == 255 then
                            cmdPos = 6
                        else
                            for k = #head, 2, -1 do
                                if head[k] ~= 0 then cmdPos = k break end
                            end
                        end
                        if not cmdPos then return false end
                        return true, { head = head, cmdPos = cmdPos, lenW = lenW, tail = tail }
                    end
                end
            end
        end
        return false
    end

    local function buildRaw(fmt, cmd, payload)
        local raw = { PK.CEF, PK.SEND_TYPE }
        for i, v in ipairs(fmt.head) do raw[#raw + 1] = (i == fmt.cmdPos) and cmd or v end
        local n = #payload
        raw[#raw + 1] = n % 256
        raw[#raw + 1] = math.floor(n / 256) % 256
        if fmt.lenW == 4 then
            raw[#raw + 1] = math.floor(n / 65536) % 256
            raw[#raw + 1] = math.floor(n / 16777216) % 256
        end
        for k = 1, n do raw[#raw + 1] = payload:byte(k) end
        for _, v in ipairs(fmt.tail) do raw[#raw + 1] = v end
        return raw
    end

    function PK.send(bs)
        local send = raknetSendBitStreamEx or raknetSendBitStream
        PK.ownSend = true
        local ok,result = pcall(send, bs, 1, 7, 0)
        PK.ownSend = false
        return ok and result~=false
    end

    local function sendCEF(cmd, payload)
        local fmt = PK.fmt or PK.default
        pcall(function()
            local raw = buildRaw(fmt, cmd, payload)
            local bs = raknetNewBitStream()
            for _, v in ipairs(raw) do
                v = v % 256
                if v > 127 then v = v - 256 end
                raknetBitStreamWriteInt8(bs, v)
            end
            PK.send(bs)
            raknetDeleteBitStream(bs)
        end)
    end

    function PK.sendCommand(command)
        local bs = raknetNewBitStream()
        raknetBitStreamWriteInt8(bs, 220)
        raknetBitStreamWriteInt8(bs, 18)
        raknetBitStreamWriteInt16(bs, #command)
        raknetBitStreamWriteString(bs, command)
        raknetBitStreamWriteInt32(bs, 0)
        local ok = PK.send(bs)
        raknetDeleteBitStream(bs)
        return ok
    end

    function sendMobileCEFClick(slot, model_id, amount)
        return PK.sendCommand(string.format('clickOnBlock|{"slot": %d, "type": 1}', slot))
    end
    function PK.hookSend(id, bs)
        if id ~= PK.CEF or PK.ownSend then return end
        local localText=CM.readClientMessage(bs)
        if localText and localText:sub(1,16)=='__edward_cm_dom|'then
            local ok,why=pcall(CM.domMessage,localText)
            if not ok and CM.dom then CM.dom.error='Ошибка локального ответа CEF: '..tostring(why)end
            return false
        end
        if localText and localText:sub(1,17)=='__edward_cm_hide|'then CM.hideMessage(localText);return false end
        local ok, raw = pcall(readRaw, bs)
        if not ok or not raw or #raw < 9 or raw[2] ~= PK.SEND_TYPE then return end
        local good, fmt = learnFormat(raw)
        if not good then return end
        local cmd = raw[fmt.cmdPos]
        local from = #fmt.head + fmt.lenW + 3
        local chars = {}
        for k = from, #raw do chars[#chars + 1] = string.char(raw[k]) end
        local payload = table.concat(chars)
        if not payload:find('"slot"', 1, true) then return end
        local changed = (not PK.fmt) or fmtKey(PK.fmt) ~= fmtKey(fmt) or PK.ev ~= cmd
        PK.fmt, PK.ev = fmt, cmd
        if changed then
            pcall(saveFmt)
            sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Формат пакета изучен и сохранён", -1)
        end
    end
end

local lastInteractPromptId = nil
local lastInteractTime = 0
local lastSeenInteractPromptId = nil

function sendMarketInteract(promptId)
    if promptId == lastInteractPromptId and (CM.now() - lastInteractTime) < 2 then
        return
    end
    lastInteractPromptId = promptId
    lastInteractTime = CM.now()

    PK.sendCommand('mobileHud.interact|ALT')
end
function PK.hookReceive(id, bs)
    if id ~= PK.CEF then return end
    local saved_offset = raknetBitStreamGetReadOffset(bs)
    local ok, text = pcall(PK.readString, bs)
    pcall(raknetBitStreamSetReadOffset, bs, saved_offset)
    if not ok or type(text) ~= "string" or text == "" then return end
    if CM.hide and text:find('event.setActiveView',1,true)then
        local view=text:match('%[%s*"([^"]+)"%s*%]')
        if view and view~='Inventory'then CM.hide.owner.active=false;CM.stopDOM();CM.releaseHide(false);PK.invOpen=false end
    end
    if CM.filterHidden and CM.filterHidden(text)then return false end

    local active = RunState.inventory_scan.active or RunState.buying_scan.active
        or RunState.selling.active or RunState.buying.active
    if text:find('event.setActiveView', 1, true) then
        if text:find('Inventory', 1, true) then
            PK.invOpen = true
        elseif text:find('%[%s*null%s*%]') then
            PK.invOpen = false
            if RunState.selling.active and RunState.selling.stage == 'closing' then
                RunState.selling.active = false
                RunState.selling.stage = ''
            end
        end
    end

    if text:find('hud.interactionButton.initializeTitle', 1, true)
       and text:find('"ALT"', 1, true) then
        lastSeenInteractPromptId = 'ALT'
        if active and not RunState.inventory_scan.active then
            local owner=RunState.selling.active and RunState.selling or RunState.buying.active and RunState.buying or RunState.buying_scan
            if owner.active and owner.stage=='waiting_dialog'and not owner.interactSent then owner.interactSent=true;sendMarketInteract('ALT')end
        end
    end

    if not text:find('event.inventory.playerInventory', 1, true) then return end
    local json = text:match('`(.-)`')
    if not json then return end
    local decoded, data = pcall(cjson.decode, json)
    if not decoded or type(data) ~= 'table' then return end
    if data.data then data={data} elseif data.items then data={{data=data}} end
    for _, entry in ipairs(data) do
        local inventory = type(entry)=='table' and entry.data
        if type(inventory)=='table'then CM.tradeInventory(inventory)end
        if inventory then CM.captureShop(inventory,entry.action)end
        if type(inventory) == 'table' and tonumber(inventory.type) == 1
           and type(inventory.items) == 'table' then
            parseMobileCEF(52, inventory, entry.action)
        end
    end
end

do
    local function reg(event, fn)
        local ok,result = pcall(function()
            local R = require("RakLua")
            return R.registerHandler(RakLuaEvents[event], fn)
        end)
        if ok and result~=false then return "RakLua" end
        local name = ({ OUTGOING_PACKET = "onSendPacket", INCOMING_PACKET = "onReceivePacket" })[event]
        if name and pcall(addEventHandler, name, fn) then return "addEventHandler" end
        return nil
    end
    local m1 = reg("INCOMING_PACKET", function(id, bs) PK.count.recv = PK.count.recv + 1 local ok,result=pcall(PK.hookReceive,id,bs);if ok then return result end end)
    local m2 = reg("OUTGOING_PACKET", function(id, bs) PK.count.send = PK.count.send + 1 local ok,result=pcall(PK.hookSend,id,bs);if ok then return result end end)
    PK.mode = (m1 or "none") .. "/" .. (m2 or "none")
end

local CYRILLIC_LOWER_MAP = {}
for i = 0, 255 do
    local char = string.char(i)
    if i >= 192 and i <= 223 then
        CYRILLIC_LOWER_MAP[char] = string.char(i + 32)
    elseif i == 168 then
        CYRILLIC_LOWER_MAP[char] = string.char(184)
    else
        CYRILLIC_LOWER_MAP[char] = string.lower(char)
    end
end

CM = { meta = {}, entries = {}, textures = {}, requested = {}, queue = {}, ready = {}, tick = 0, scale = 1, started = false, selectedColor = nil, colors = {}, indexReady = false }
function CM.k(v) return v * CM.scale end
function CM.rgba(r,g,b,a) return imgui.ImVec4(r/255,g/255,b/255,a or 1) end
function CM.u16(s,i) local a,b=s:byte(i,i+1); return a+b*256 end
function CM.u32(s,i) local a,b,c,d=s:byte(i,i+3); return a+b*256+c*65536+d*16777216 end
function CM.paths(name)
    local p = {'/storage/emulated/0/Android/data/com.rodina21.game.edward/files/'..name, '/sdcard/Android/data/com.rodina21.game.edward/files/'..name}
    if type(getGameDirectory)=='function' then local ok,d=pcall(getGameDirectory); if ok and d then table.insert(p,1,d..'/'..name) end end
    return p
end
function CM.accessory(item)
    local id=tonumber(item.model_id or item.index or item.item)
    if type(catalog_items)=='table'then
        if CM.catalogKindsSource~=catalog_items then
            CM.catalogKinds={};CM.catalogKindsSource=catalog_items
            for _,entry in ipairs(catalog_items)do
                local key=tonumber(entry.index or entry.model_id)
                if key and type(entry.accessory)=='boolean'then CM.catalogKinds[key]=entry.accessory end
            end
        end
        if id and CM.catalogKinds[id]~=nil then return CM.catalogKinds[id]end
    end
    if type(item.accessory)=='boolean'then return item.accessory end
    local m=id and CM.meta[id]
    return m and m.accessory==true or false
end

function CM.color(item)
    if item.color_id~=nil then return math.max(0,math.floor(tonumber(item.color_id) or 0)) end
    return math.max(0,math.floor(tonumber(item.amount) or 0))
end
function CM.iconStamp(path,size)
    local a=lfs.attributes(path)
    return tostring(size)..'_'..tostring(a and a.modification or 0)
end
function CM.loadIconIndex(file,path)
    local size=file:seek('end');if not size or size<22 then return false end
    local n=math.min(size,65557);file:seek('set',size-n);local tail=file:read(n);local e
    for j=#tail-21,1,-1 do
        if tail:sub(j,j+3)=='PK\5\6'and j+21+CM.u16(tail,j+20)==#tail then e=j;break end
    end
    if not e then return false end
    local stamp=CM.iconStamp(path,size)
    local count,off,centralSize=CM.u16(tail,e+10),CM.u32(tail,e+16),CM.u32(tail,e+12)
    if off+centralSize>size or count==65535 then return false end
    local cached=readJsonFromDisk(ROOT_DIR..'cm_icon_index_v2.json')
    if cached.schema==2 and cached.path==path and cached.stamp==stamp and cached.count==count and cached.offset==off and cached.centralSize==centralSize and type(cached.entries)=='table'then
        local valid=true;local entries={};local checked=0
        for key,v in pairs(cached.entries)do
            if type(key)~='string'or type(v)~='table'or type(v[1])~='number'or type(v[2])~='number'or type(v[3])~='number'or type(v[4])~='number'or v[1]<0 or v[2]<0 or v[1]+v[2]+30>size then valid=false;break end
            entries[key]={off=v[1],size=v[2],method=v[3],crc=v[4]}
            checked=checked+1;if checked%128==0 then wait(0)end
        end
        if valid and checked==cached.icons then CM.entries=entries;CM.archiveStamp=stamp;CM.cacheIndexHit=true;return true end
    end
    local entries,serialized={},{};local icons=0;file:seek('set',off)
    for i=1,count do
        local h=file:read(46);if not h or #h<46 or h:sub(1,4)~='PK\1\2'then return false end
        local nl,xl,cl=CM.u16(h,29),CM.u16(h,31),CM.u16(h,33)
        local name=file:read(nl);if not name or #name~=nl then return false end
        file:seek('cur',xl+cl)
        local icon=name:match('^icons/48/(.+)$')
        if icon then
            local entry={off=CM.u32(h,43),size=CM.u32(h,21),method=CM.u16(h,11),crc=CM.u32(h,17)}
            entries[icon]=entry;serialized[icon]={entry.off,entry.size,entry.method,entry.crc};icons=icons+1
        end
        if i%128==0 then wait(0)end
    end
    CM.entries=entries;CM.archiveStamp=stamp;CM.cacheIndexHit=false
    writeJsonToDisk(ROOT_DIR..'cm_icon_index_v2.json',{schema=2,path=path,stamp=stamp,count=count,offset=off,centralSize=centralSize,icons=icons,entries=serialized})
    return true
end
function CM.cachedIconPath(key,entry)
    local dir=ROOT_DIR..'.icons48_v2/'
    return dir..key:gsub('[^%w%.%-_]','_')..'_'..string.format('%08x',entry.crc)..'_'..tostring(entry.size)..'.png'
end
function CM.validCachedIcon(path)
    local a=lfs.attributes(path)
    return a and a.mode=='file'and a.size>8
end
function CM.prepareIcon(key)
    local ent=CM.entries[key]
    if not ent or not CM.archive or ent.method~=0 or ent.size>=262144 then CM.requested[key]='failed';return false end
    local path=CM.cachedIconPath(key,ent)
    if CM.validCachedIcon(path)then CM.ready[key]={path=path};return true end
    local old=ROOT_DIR..'.icons48_'..CM.archiveStamp..'/'..key:gsub('[^%w%.%-_]','_')..'.png'
    if CM.validCachedIcon(old)then
        local f=io.open(old,'rb');local data=f and f:read('*a');if f then f:close()end
        if data then local out=io.open(path,'wb');if out then local ok=out:write(data);out:close();if ok then CM.ready[key]={path=path};return true end end end
    end
    local ok,data=pcall(function()
        CM.archive:seek('set',ent.off);local h=CM.archive:read(30)
        if not h or #h~=30 or h:sub(1,4)~='PK\3\4'then error('invalid icon entry')end
        CM.archive:seek('set',ent.off+30+CM.u16(h,27)+CM.u16(h,29))
        local bytes=CM.archive:read(ent.size);if not bytes or #bytes~=ent.size then error('incomplete icon')end
        return bytes
    end)
    if ok and CM.png({data=data,path=path})then CM.ready[key]={path=path}else CM.requested[key]='failed'end
    return false
end

function CM.hideIconCache()
    pcall(lfs.mkdir,ROOT_DIR)
    local function hide(dir)
        local f=io.open(dir..'.nomedia','ab')
        if f then f:close()end
    end
    hide(ROOT_DIR)
    local legacy={}
    for name in lfs.dir(ROOT_DIR)do
        if name=='icons48_v2' or name:match('^icons48_%d+_%d+$')then legacy[#legacy+1]=name end
    end
    for _,name in ipairs(legacy)do
        local old=ROOT_DIR..name
        if lfs.attributes(old,'mode')=='directory' then
            hide(old..'/')
            if not lfs.attributes(ROOT_DIR..'.'..name)then os.rename(old,ROOT_DIR..'.'..name)end
        end
    end
    local dir=ROOT_DIR..'.icons48_v2/'
    pcall(lfs.mkdir,dir)
    hide(dir)
end
function CM.initialize()
    if CM.started then return end; CM.started=true
    pcall(CM.hideIconCache)
    lua_thread.create(function()
        for _,path in ipairs(CM.paths('items.json')) do
            local f=io.open(path,'rb')
            if f then
                local raw=f:read('*a'); f:close()
                local ok,items=pcall(cjson.decode,raw)
                if ok and type(items)=='table' then
                    for i,it in ipairs(items) do
                        CM.meta[tonumber(it.id)]={icon=tostring(it.icon or (tostring(it.id)..'.webp')),accessory=tonumber(it.type)==2,kind=tonumber(it.type),stack=tonumber(it.stack),name=u8:decode(it.name or '')}
                        if i%128==0 then wait(0) end
                    end
                    break
                end
            end
        end
        for _,path in ipairs(CM.paths('items.zip')) do
            local f=io.open(path,'rb')
            if f then
                if CM.loadIconIndex(f,path)then CM.archive=f;CM.indexReady=true;break end
                f:close()
            end
        end
        CM.indexReady=true
        CM.metadataReady=true
        local dir=ROOT_DIR..'.icons48_v2/'
        pcall(lfs.mkdir,ROOT_DIR);pcall(lfs.mkdir,dir)
        while true do
            wait(25)
            if menu_open[0] and #CM.queue>0 and CM.now()-(CM.lastMotion or 0)>.22 then
                for i=1,8 do
                    local key=table.remove(CM.queue,1);if not key then break end
                    if not CM.prepareIcon(key)then break end
                end
            end
        end
    end)
end
function CM.png(src)
    if doesFileExist(src.path) then return true end
    local webp=src.path..'.webp';local f=io.open(webp,'wb');if not f then return false end;f:write(src.data);f:close()
    local refs={};local env=require('android.jnienv')
    local function ref(v) if v~=nil then refs[#refs+1]=v end;return v end
    local stream
    local ok=pcall(function()
        local a=ref(env.NewStringUTF(webp));local b=ref(env.NewStringUTF(src.path))
        local bitmap=ref(androidEnvUtil.CallStaticObjectMethod('android/graphics/BitmapFactory','decodeFile','(Ljava/lang/String;)Landroid/graphics/Bitmap;',a))
        if bitmap==nil then error('icon decode failed') end
        local fmt=ref(androidEnvUtil.GetStaticObjectField('android/graphics/Bitmap$CompressFormat','PNG','Landroid/graphics/Bitmap$CompressFormat;'))
        stream=ref(androidEnvUtil.CallConstructor('java/io/FileOutputStream','(Ljava/lang/String;)V',b))
        if stream==nil or fmt==nil then error('icon stream unavailable') end
        local written=androidEnvUtil.CallBooleanMethod(bitmap,'compress','(Landroid/graphics/Bitmap$CompressFormat;ILjava/io/OutputStream;)Z',fmt,ffi.cast('jint',100),stream)
        if written==false or written==0 then error('icon encode failed')end
    end)
    if stream~=nil then pcall(androidEnvUtil.CallVoidMethod,stream,'close','()V')end
    for _,v in ipairs(refs)do if v~=nil then pcall(env.DeleteLocalRef,v)end end
    os.remove(webp);if not ok then os.remove(src.path)end;return ok
end
function CM.texture(item)
    local id=tonumber(item.model_id or item.index); if not id then return end
    local meta=CM.meta[id]; local key=meta and meta.icon or (tostring(id)..'.webp')
    local rec=CM.textures[key];if rec then rec.used=CM.tick;return rec.handle end
    if not CM.requested[key] and CM.indexReady then CM.requested[key]=true;CM.queue[#CM.queue+1]=key end
end
function CM.upload()
    CM.tick=CM.tick+1
    if not menu_open[0] or CM.now()-(CM.lastMotion or 0)<.22 or CM.tick%2~=0 then return end
    local key,src=next(CM.ready);if not key then return end;CM.ready[key]=nil
    local ok,tex=pcall(function()
        return imgui.CreateTextureFromFile(src.path)
    end)
    if ok and tex and tex~=0 then
        local count,old,stamp=0,nil,math.huge
        for k,v in pairs(CM.textures) do count=count+1;if v.used<CM.tick-2 and v.used<stamp then old,stamp=k,v.used end end
        if count>=96 and old then pcall(imgui.ReleaseTexture,CM.textures[old].handle);CM.textures[old]=nil;CM.requested[old]=nil end
        CM.textures[key]={handle=tex,used=CM.tick}
    else CM.requested[key]='failed' end
end
function CM.icon(item,x,y,size)
    local dl=imgui.GetWindowDrawList();local p=imgui.ImVec2(x,y)
    dl:AddRectFilled(p,imgui.ImVec2(x+size,y+size),imgui.ColorConvertFloat4ToU32(Palette.bg_main),CM.k(10))
    local tex=CM.texture(item)
    if tex then dl:AddImage(tex,imgui.ImVec2(x+CM.k(4),y+CM.k(4)),imgui.ImVec2(x+size-CM.k(4),y+size-CM.k(4))) end
end
function CM.text(x,y,text,color,maxw)
    local dl=imgui.GetWindowDrawList()
    if maxw then dl:PushClipRect(imgui.ImVec2(x,y),imgui.ImVec2(x+maxw,y+imgui.GetTextLineHeight()+2),true) end
    dl:AddText(imgui.ImVec2(x,y),imgui.ColorConvertFloat4ToU32(color or Palette.text_primary),text)
    if maxw then dl:PopClipRect() end
end
function CM.scroll(key)
    local io=imgui.GetIO();local st=CM[key] or {};CM[key]=st
    if imgui.IsWindowHovered() and imgui.IsMouseClicked(0)then st.y=io.MousePos.y;st.start=st.y;st.drag=false end
    if st.y and imgui.IsMouseDown(0)then
        if math.abs(io.MousePos.y-st.start)>3 then st.drag=true end
        if st.drag then imgui.SetScrollY(imgui.GetScrollY()+st.y-io.MousePos.y);CM.lastMotion=CM.now() end
        st.y=io.MousePos.y
    elseif not imgui.IsMouseDown(0)then
        if st.drag then st.releaseAt=CM.now()end;st.y=nil;st.drag=false
    end
    return st.drag or CM.now()-(st.releaseAt or -100)<.12
end
function CM.start(isSell)
    if CM.copy.stage=='choose'or CM.copy.stage=='name'then return end
    if RunState.buying.active or RunState.selling.active or RunState.inventory_scan.active or RunState.buying_scan.active then return end
    local target,error=CM.activeConfig(isSell)
    if not target or #target==0 then sampAddChatMessage('{FF0000}| {FFFF00}Central Market {FFFFFF}'..(error or'Нет незаблокированных товаров для запуска.'),-1);return end
    CM.copy.armed=false;CM.copy.stage='idle'
    local state={active=true,stage='waiting_dialog',current_idx=1,total=#target,current_item=nil,config=target}
    if isSell then RunState.selling=state else RunState.buying=state end
    menu_open[0]=false
    lua_thread.create(function()
        if not isSell then CM.releaseHide(false) end
        local ok,why=true,nil
        if isSell then ok,why=CM.prepareHide(state) end
        if not ok then CM.fail(state,why);return end
        if not state.active then return end
        watchShopProximity(function()return isSell and RunState.selling or RunState.buying end,45000)
        if lastSeenInteractPromptId then state.interactSent=true;sendMarketInteract(lastSeenInteractPromptId)end
    end)
end

function CM.now()
    if CM.clock then return CM.clock() end
    local ok,sock=pcall(require,'socket');CM.clock=ok and type(sock.gettime)=='function' and sock.gettime or (type(getGameTimer)=='function' and function()return getGameTimer()/1000 end or os.time)
    return CM.clock()
end
function CM.touch(v) return math.max(48,CM.k(v)) end
CM.colorNames={'Без цвета','Красный','Тёмно-оранжевый','Оранжевый','Жёлтый','Зелёный','Голубой','Синий','Розовый','Малиновый'}
CM.swatches={{.50,.55,.60},{.94,.12,.16},{.76,.27,.04},{1,.49,.08},{1,.85,.12},{.18,.77,.28},{.21,.80,.98},{.18,.34,.94},{1,.49,.74},{.82,.08,.36}}
function CM.blocked(it,allowUnknown)
    if CM.isUserLocked and CM.isUserLocked(it,true)then return 'Заблокировано вами'end
    local untilTime=tonumber(it.time) or 0
    if untilTime>os.time() then return 'КД '..CM.duration(untilTime-os.time()) end
    if it.dom_timed then return 'КД' end
    if it.dom_blocked then return 'Недоступен' end
    if tonumber(it.cooldown) and tonumber(it.cooldown)>0 then return 'КД' end
    if it.is_use==true or tonumber(it.is_use)==1 then return 'Используется' end
    if it.hold==true or tonumber(it.hold)==1 then return 'Закреплён' end
    if tonumber(it.blackout)==1 or it.blackout==true then return 'Недоступен' end
    if it.available==false or tonumber(it.available)==0 then return 'Недоступен' end
    if not (allowUnknown and it.amount==nil) and (not tonumber(it.amount) or tonumber(it.amount)<1) then return 'Количество неизвестно' end
end
function CM.duration(n)
    n=math.max(0,math.floor(n));return string.format('%02d:%02d:%02d',math.floor(n/3600),math.floor(n/60)%60,n%60)
end
function CM.details(it)
    local t={'Слот '..tostring(it.slot or '?'),tostring(it.amount or '?')..' шт.'}
    if tonumber(it.rating) and tonumber(it.rating)>=0 then t[#t+1]='Рейтинг '..it.rating end
    if tonumber(it.quality) and tonumber(it.quality)>=0 then t[#t+1]='Кач. '..it.quality end
    if tonumber(it.enchant) and tonumber(it.enchant)>0 then t[#t+1]='+'..it.enchant end
    local blocked=CM.blocked(it);if blocked then t[#t+1]=blocked end
    return table.concat(t,'  /  ')
end
function CM.add(item,target,path,isSell)
    if CM.isUserLocked(item,isSell)then return end
    if isSell and CM.blocked(item) then return end
    for _,v in ipairs(target)do
        if isSell and v.source_slot~=nil and tonumber(v.source_slot)==tonumber(item.slot) and tonumber(v.model_id)==tonumber(item.model_id or item.index) then return end
    end
    local it={name=item.name,model_id=item.model_id or item.index,amount=item.amount or item.max_amount or 1,max_amount=item.amount or item.max_amount,price=isSell and Prefs.default_sell_price or Prefs.default_buy_price,use_max=isSell==true}
    if isSell then
        it.accessory=item.accessory;it.source_slot=item.slot;it.plate=item.plate;it.charge=item.charge;it.quality=item.quality;it.rating=item.rating;it.enchant=item.enchant
    else it.accessory=CM.accessory(item);if it.accessory then it.color_id=0 end end
    target[#target+1]=it;writeJsonToDisk(path,target)
end
function CM.groups(source,query,isSell,cache)
    if cache.source~=source or cache.query~=query or cache.revision~=(CM.inventoryRevision or 0) or cache.expansion~=CM.expansion or cache.lockRevision~=(CM.lockRevision or 0) then
        cache.groups={};local map={}
        for _,it in ipairs(source)do
            if query=='' or toLowerRu(it.name or ''):find(query,1,true) or
               (it.plate and it.plate:lower():gsub('%s',''):find((query:lower():gsub('%s','')),1,true))then
                local key=tostring(it.model_id or it.index or it.name)
                if isSell and (it.enchant or it.quality)then key=key..':q'..tostring(it.quality)..':e'..tostring(it.enchant)end
                if isSell and it.plate then key=key..':'..it.plate..':'..tostring(it.charge or '')end
                local group=map[key]
                if not group then group={key=key,name=it.name,model_id=it.model_id,index=it.index,variants={},amount=0};map[key]=group;cache.groups[#cache.groups+1]=group end
                group.variants[#group.variants+1]=it;group.amount=group.amount+(tonumber(it.amount or it.max_amount)or 0);if isSell and not tonumber(it.amount)then group.unknown=(group.unknown or 0)+1 end
            end
        end
        for ordinal,g in ipairs(cache.groups)do g.ordinal=ordinal;g.locked=CM.groupLocked(g,isSell)end
        table.sort(cache.groups,function(a,b)if a.locked~=b.locked then return not a.locked end;return a.ordinal<b.ordinal end)
        cache.rows={}
        CM.expanded=CM.expanded or {}
        for _,g in ipairs(cache.groups)do
            cache.rows[#cache.rows+1]={group=g,item=g.variants[1]}
            if isSell and CM.expanded[g.key] and #g.variants>1 then
                local ordered={};for _,v in ipairs(g.variants)do ordered[#ordered+1]=v end
                table.sort(ordered,function(a,b)local al,bl=CM.isUserLocked(a,true),CM.isUserLocked(b,true);if al~=bl then return not al end;return(a.slot or 0)<(b.slot or 0)end)
                for _,it in ipairs(ordered)do cache.rows[#cache.rows+1]={group=g,item=it,child=true}end
            end
        end
        cache.source=source;cache.query=query;cache.revision=CM.inventoryRevision or 0;cache.expansion=CM.expansion;cache.lockRevision=CM.lockRevision or 0
    end
    return cache.rows
end
function CM.fail(state,label)
    if not state or not state.active then return end
    print('[Central Market] stage='..tostring(state.stage)..' error='..tostring(label))
    state.active=false;state.stage='error';state.error=label
    if state==RunState.inventory_scan and CM.stopDOM then CM.stopDOM();sendMobileCEFClose()end
    if CM.hide and CM.hide.owner==state then CM.hide.ending=CM.now()end
    menu_open[0]=true
    sampAddChatMessage('{FF0000}| {FFFF00}Central Market {FFFFFF}'..label..' {FF0000}By {00FFFF}Edward',-1)
end
function CM.watchdog()
    for _,entry in ipairs({{RunState.inventory_scan,'Инвентарь'},{RunState.buying_scan,'Каталог'},{RunState.selling,'Продажа'},{RunState.buying,'Скупка'}})do
        local st,label=entry[1],entry[2]
        if st.active then
            local now=CM.now()
            local sig=tostring(st.stage)..':'..tostring(st.current_page)..':'..tostring(st.current_idx)..':'..tostring(st.last_packet_time or 0)..':'..tostring(st.progress or 0)
            if sig~=st.watchSig then st.watchSig=sig;st.watchAt=now end
            local limit=(st==RunState.selling or st==RunState.buying)and 45 or 18
            if now-(st.watchAt or now)>limit then
                if st.stage=='closing' then st.active=false;menu_open[0]=true
                else CM.fail(st,label..': нет ответа более '..limit..' секунд. Этап: '..tostring(st.stage)..(st.expectedSlots and(' ('..tostring(st.seenCount or 0)..'/'..st.expectedSlots..' слотов)')or'')..'. Повторите действие.') end
            end
        else st.watchSig=nil end
    end
end
function CM.row(raw,name)
    local kind=labelKind(raw.item,raw.accessory)
    local amount=(kind=='Q' or kind=='N') and 1 or tonumber(raw.amount)
    return {name=name,slot=tonumber(raw.slot),model_id=tonumber(raw.item),amount=amount,max_amount=amount,
        quality=tonumber(raw.quality),rating=tonumber(raw.rating),enchant=tonumber(raw.enchant),time=tonumber(raw.time),cooldown=tonumber(raw.cooldown),amount_source=raw.amount_source,plate=raw.plate,charge=tonumber(raw.charge),dom_text=raw.dom_text,dom_blocked=raw.dom_blocked,dom_timed=raw.dom_timed,accessory=raw.accessory,
        available=raw.available,is_use=raw.is_use,hold=raw.hold,blackout=raw.blackout,text=raw.text,description=raw.description}
end

function CM.resetInventory()
    CM.inventory={slots={},observed={},count=0,maxSlots=nil}
    stock_items={};list_cache_sell.query=nil
    CM.inventoryRevision=(CM.inventoryRevision or 0)+1
end
function CM.updateInventory(data,action)
    CM.inventory=CM.inventory or {slots={},observed={},count=0}
    local inv=CM.inventory;local expected=tonumber(data.max_slot)
    if expected and expected>=1 and expected<=16384 then inv.maxSlots=math.floor(expected)end
    for _,raw in pairs(data.items or {})do
        if type(raw)=='table'then
            local slot=tonumber(raw.slot)
            if slot and slot>=0 and slot%1==0 and slot<16384 then
                if not inv.observed[slot]then inv.observed[slot]=true;inv.count=inv.count+1 end
                local id=tonumber(raw.item);local old=inv.slots[slot]
                if not id or id<=0 then inv.slots[slot]=nil
                else
                    local merged={}
                    if tonumber(action)==2 and old and tonumber(old.item)==id then for k,v in pairs(old)do merged[k]=v end end
                    for k,v in pairs(raw)do merged[k]=v end
                    merged.slot=slot;inv.slots[slot]=merged
                end
            end
        end
    end
    CM.inventoryRevision=(CM.inventoryRevision or 0)+1
    return inv
end
function CM.inventoryRows()
    local rows={}
    for slot,raw in pairs(CM.inventory and CM.inventory.slots or {})do
        local id=tonumber(raw.item)
        if id and id>0 then
            local name=name_lookup[tostring(id)] or(CM.meta[id]and CM.meta[id].name)or('Предмет #'..id)
            local it=CM.row(raw,name);it.slot=slot;rows[#rows+1]=it
        end
    end
    table.sort(rows,function(a,b)return a.slot<b.slot end)
    return rows
end
function CM.inventoryStats()
    local result={occupied=0,quantityKnown=0,quantityUnknown=0,seen=CM.inventory and CM.inventory.count or 0,maxSlots=CM.inventory and CM.inventory.maxSlots}
    for _,raw in pairs(CM.inventory and CM.inventory.slots or {})do
        result.occupied=result.occupied+1
        if tonumber(raw.amount)then result.quantityKnown=result.quantityKnown+1 else result.quantityUnknown=result.quantityUnknown+1 end
    end
    return result
end

-- A saved slot is a preference. The variant must still match after a move.
local function variantValue(key,value)
    local n=tonumber(value)
    if n==-1 or (key=='enchant' and n==0) then return nil end
    return n
end
function CM.sameVariant(config,row)
    if (config.plate or '')~=(row.plate or '') then return false end
    for _,key in ipairs({'quality','rating','enchant'})do
        if variantValue(key,config[key])~=variantValue(key,row[key]) then return false end
    end
    return true
end

function CM.salePlan(config,rows)
    local plan,reserved,bySlot,byId={},{},{},{}
    for _,row in ipairs(rows)do
        if row.slot~=nil and row.model_id and not CM.blocked(row,true)then
            bySlot[row.slot]=row
            local pool=byId[row.model_id] or {}
            byId[row.model_id]=pool;pool[#pool+1]=row
        end
    end
    local function take(job,row)
        if not row or reserved[row.slot] or row.model_id~=job.id or not CM.sameVariant(job.cfg,row) then return false end
        reserved[row.slot]=true
        job.rows[#job.rows+1]=row
        return true
    end
    -- Reserve all surviving original positions before allocating replacements.
    for i,cfg in ipairs(config)do
        local id=tonumber(cfg.model_id or cfg.index)
        if not id and cfg.name then
            for _,it in ipairs(stock_items or {})do
                if it.name==cfg.name then
                    if id and id~=tonumber(it.model_id) then id=nil;break end
                    id=tonumber(it.model_id)
                end
            end
        end
        local job={id=id,cfg=cfg,rows={}}
        plan[i]=job
        take(job,bySlot[tonumber(cfg.source_slot)])
    end
    for _,job in ipairs(plan)do
        if #job.rows==0 then
            local pool=byId[job.id] or {}
            local variant=false
            for _,row in ipairs(pool)do
                if CM.sameVariant(job.cfg,row)then variant=true end
                if take(job,row)then break end
            end
            if #pool>0 and not variant then job.mismatch=true end
        end
    end
    -- Only group entries without a saved slot may consume remaining stacks.
    for _,job in ipairs(plan)do
        if job.cfg.source_slot==nil and job.cfg.use_max then
            for _,row in ipairs(byId[job.id] or {})do take(job,row)end
        end
    end
    return plan
end

CM.locks=readJsonFromDisk(ROOT_DIR..'cm_locks.json')
if type(CM.locks.sell)~='table'then CM.locks.sell={}end
if type(CM.locks.buy)~='table'then CM.locks.buy={}end
function CM.lockKey(it,isSell,group)
    local id=tostring(it.model_id or it.index or it.item or '')
    local slot=it.source_slot;if slot==nil then slot=it.slot end
    return isSell and not group and slot~=nil and('slot:'..slot..':'..id)or('id:'..id)
end
function CM.isUserLocked(it,isSell)
    if not isSell then return false end
    if not CM.locks then return false end
    local map=isSell and CM.locks.sell or CM.locks.buy
    return map[CM.lockKey(it,isSell,true)]==true or map[CM.lockKey(it,isSell,false)]==true
end
function CM.groupLocked(g,isSell)
    for _,it in ipairs(g.variants)do if not CM.isUserLocked(it,isSell)then return false end end
    return #g.variants>0
end
function CM.toggleLock(it,isSell,variants)
    if not isSell then return end
    local map=isSell and CM.locks.sell or CM.locks.buy
    if variants then
        local locked=true;for _,v in ipairs(variants)do if not CM.isUserLocked(v,isSell)then locked=false end end
        if locked then map[CM.lockKey(it,isSell,true)]=nil end
        for _,v in ipairs(variants)do map[CM.lockKey(v,isSell,false)]=not locked or nil end
    else
        local key=CM.lockKey(it,isSell,false)
        if CM.isUserLocked(it,isSell)then map[key]=nil;map[CM.lockKey(it,isSell,true)]=nil else map[key]=true end
    end
    writeJsonToDisk(ROOT_DIR..'cm_locks.json',CM.locks)
    CM.lockRevision=(CM.lockRevision or 0)+1
end
function CM.slotText(n)
    local last=n%10;local teen=n%100
    return tostring(n)..' '..((teen>=11 and teen<=14)and'слотов'or(last==1 and'слот'or(last>=2 and last<=4 and'слота'or'слотов')))
end
function CM.activeConfig(isSell)
    local active={};local src=isSell and sell_cfg or buy_cfg
    for _,it in ipairs(src)do
        if not CM.isUserLocked(it,isSell)then
            if it.needs_color then return nil,'Выберите цвет аксессуара '..tostring(it.name)end
            if not tonumber(it.price)or tonumber(it.price)<=0 then return nil,'Укажите цену для '..tostring(it.name)end
            if not(not isSell and CM.accessory(it))and(not tonumber(it.amount)or tonumber(it.amount)<1)then return nil,'Укажите количество для '..tostring(it.name)end
            local copy={};for k,v in pairs(it)do copy[k]=v end;active[#active+1]=copy
        end
    end
    return active
end
function CM.displayName(it)
 local name=it.name or'Без названия'
 if name:match('^Предмет%s*#?%d+$')then return'Без названия'end
 return name
end
function CM.badges(it,x,y,width)
    local k=CM.k;local dl=imgui.GetWindowDrawList();local limit=x+width;local drawn=false
    local function tag(value,bg,fg)
        local text=u8(value);local pad=k(8);local size=imgui.CalcTextSize(text).x+2*pad
        if x+size>limit and drawn then return end
        local fit=math.min(limit-x,size)
        if fit<=2*pad then return end
        dl:AddRectFilled(imgui.ImVec2(x,y-k(3)),imgui.ImVec2(x+fit,y+imgui.GetTextLineHeight()+k(3)),imgui.ColorConvertFloat4ToU32(bg),k(7))
        CM.text(x+pad,y,text,fg,fit-2*pad)
        x=x+fit+k(6);drawn=true
    end
    if it.plate then tag(it.plate,CM.rgba(203,225,246),CM.rgba(16,37,58))end
    if it.charge then tag(it.charge..'%',CM.rgba(17,69,58),CM.rgba(108,247,185))end
    if it.quality and it.quality>=0 then tag('Кач. '..it.quality,CM.rgba(62,48,91),CM.rgba(220,195,255))end
    if it.enchant and it.enchant>0 then tag('+'..it.enchant,CM.rgba(83,54,24),CM.rgba(255,199,109))end
    if it.rating and it.rating>=0 then tag('Рейтинг '..it.rating,CM.rgba(27,61,83),CM.rgba(148,214,251))end
    return drawn
end
function CM.drawSource(row,j,isSell,target,path,chosen,drag,stride)
    local k=CM.k;local g,it=row.group,row.item;local p=imgui.GetCursorScreenPos();local w=imgui.GetContentRegionAvail().x;local dl=imgui.GetWindowDrawList();local h=stride-k(12)
    local candidate=it;local allBlocked=true
    if not row.child and isSell then
        candidate=nil
        for _,v in ipairs(g.variants)do
            if not CM.blocked(v)then allBlocked=false;if not chosen[tostring(v.model_id)..':'..tostring(v.slot)]and not candidate then candidate=v end end
        end
    else allBlocked=isSell and CM.blocked(it)~=nil or CM.isUserLocked(it,isSell)end
    local locked=row.child and CM.isUserLocked(it,isSell)or(not row.child and CM.groupLocked(g,isSell))
    local bg=locked and CM.rgba(37,38,44)or(row.child and CM.rgba(19,34,44)or Palette.bg_secondary)
    dl:AddRectFilled(p,imgui.ImVec2(p.x+w,p.y+h),imgui.ColorConvertFloat4ToU32(bg),k(12))
    CM.icon(it,p.x+k(row.child and 22 or 10),p.y+k(22),k(66))
    local x=p.x+k(row.child and 100 or 88)
    CM.text(x,p.y+k(10),u8(CM.displayName(g)),locked and Palette.text_secondary or nil,w-(x-p.x)-k(65))
    local line1,line2
    if not row.child and #g.variants>1 then
        line1='Всего '..CM.slotText(#g.variants)
        local single=labelKind(it.model_id,it.accessory)
        line2=(single=='N' or single=='Q')and 'По 1 шт.' or (g.unknown and('Количество: '..g.amount..' + ?')or('Количество: '..g.amount))
    else
        line1=isSell and(tostring(it.amount or '?')..' шт. / '..CM.slotText(1))or'Нажмите, чтобы добавить'
        line2=''
    end
    if locked then line2='Заблокировано вами'elseif allBlocked and isSell then line2=CM.blocked(it)or'Недоступен'end
    local width=w-(x-p.x)-k(140)
    local group=not row.child and #g.variants>1
    local badges=isSell and (it.plate or it.enchant or it.quality or not group) and CM.badges(it,x,p.y+k(96),width)
    if badges and line2~='' then line1=line1..' / '..line2 end
    CM.text(x,p.y+k(52),u8(line1),Palette.text_secondary,width)
    if not badges then CM.text(x,p.y+k(94),u8(line2),locked and Palette.accent_danger or Palette.text_secondary,width)end
    imgui.SetCursorScreenPos(p)
    imgui.InvisibleButton('##cm_card'..j,imgui.ImVec2(math.max(20,w-k(isSell and 140 or 70)),h))
    local cardClick=imgui.IsItemHovered()and imgui.IsMouseReleased(0)
    if isSell then
        imgui.SetCursorScreenPos(imgui.ImVec2(p.x+w-k(62),p.y+k(4)))
        if imgui.Button(fa(locked and'lock'or'lock_open')..'##cm_lock'..j,imgui.ImVec2(k(56),CM.touch(56)))and not drag then CM.toggleLock(it,isSell,not row.child and g.variants or nil)end
    end
    local buttonY=p.y+h-CM.touch(62)-k(4)
    if isSell and not row.child and #g.variants>1 then
        imgui.SetCursorScreenPos(imgui.ImVec2(p.x+w-k(128),buttonY))
        if imgui.Button((CM.expanded[g.key]and'-'or'>')..'##cm_expand'..j,imgui.ImVec2(k(56),CM.touch(62)))and not drag then CM.expanded[g.key]=not CM.expanded[g.key];CM.expansion=(CM.expansion or 0)+1 end
    end
    local selected=isSell and(not candidate or chosen[tostring(candidate.model_id)..':'..tostring(candidate.slot)])or false
    imgui.SetCursorScreenPos(imgui.ImVec2(p.x+w-k(64),buttonY));imgui.PushFont(fnt_icons_lg)
    local clicked=imgui.Button((selected and fa('check')or fa('plus'))..'##cm_add'..j,imgui.ImVec2(k(58),CM.touch(62)))
    imgui.PopFont()
    if(clicked or cardClick)and not drag and not allBlocked and not selected and candidate then CM.add(candidate,target,path,isSell)end
    imgui.SetCursorScreenPos(imgui.ImVec2(p.x,p.y+stride));imgui.Dummy(imgui.ImVec2(1,0))
end

CM.hideJS=[==[(function(){
var id=__HIDE__,state=window.__edwardCMHidden;
if(state)state.dispose(false);
var style=document.createElement('style');style.id='edward-cm-hidden';
style.textContent='.view-inventory,.inventory,.inventory-main,.inventory__character-wrapper,.inventory__main-inventory-wrapper,.inventory-grid,.inventory-grid *,.inventory-item-hoc,.inventory-item-hoc *,.inventory-item,.inventory-item *{visibility:hidden!important;opacity:0!important;pointer-events:none!important}';document.head.appendChild(style);
var deadline=Date.now()+5000,marked=new Set(),frame=0;
var attr='data-edward-cm-panel',selector='['+attr+'="'+id+'"]';
style.textContent+=selector+','+selector+'::before,'+selector+'::after{opacity:0!important;visibility:hidden!important;pointer-events:none!important;transition:none!important}';
function refresh(){
 frame=0;
 var next=new Set(),visited=new Set();
 document.querySelectorAll('.inventory-grid,.inventory-grid__grid,.inventory-item-hoc').forEach(function(cell){
  for(var p=cell.parentElement;p&&p!==document.body&&p!==document.documentElement;p=p.parentElement){
   if(visited.has(p))break;
   visited.add(p);
   var r=p.getBoundingClientRect();
   if(r.width>innerWidth*0.72)break;
   if(r.width<innerWidth*0.18||r.height<innerHeight*0.25)continue;
   if(p.querySelector('[role="dialog"],.view-hud,.mobile-hud'))break;
   next.add(p);
  }
 });
 marked.forEach(function(p){if(!next.has(p))p.removeAttribute(attr);});
 next.forEach(function(p){if(!marked.has(p))p.setAttribute(attr,id);});
 marked=next;
}
function schedule(){if(!frame)frame=requestAnimationFrame(refresh);}
function hasGrid(n){
 var q='.inventory-grid,.inventory-grid__grid,.inventory-item-hoc';
 return n.nodeType===1&&(n.matches(q)||n.querySelector(q));
}
var observer=new MutationObserver(function(changes){
 for(var i=0;i<changes.length;i++){
  var c=changes[i];
  if(c.target.nodeType===1&&c.target.closest('.inventory-grid'))continue;
  if(Array.prototype.some.call(c.addedNodes,hasGrid)||Array.prototype.some.call(c.removedNodes,hasGrid)){schedule();break;}
 }
});
observer.observe(document.body,{childList:true,subtree:true});
addEventListener('resize',schedule);refresh();
state={id:id,touch:function(){deadline=Date.now()+5000;schedule();},dispose:function(restore){
clearInterval(state.timer);observer.disconnect();removeEventListener('resize',schedule);
if(frame)cancelAnimationFrame(frame);
marked.forEach(function(p){p.removeAttribute(attr);});marked.clear();style.remove();
if(window.__edwardCMHidden===state)delete window.__edwardCMHidden;
var grid=document.querySelector('.inventory-main .inventory-grid');if(restore&&grid&&grid.getClientRects().length&&typeof window.executeEvent==='function')window.executeEvent('cef.toggleServerCursor','[true,true]');}};
state.timer=setInterval(function(){if(Date.now()>deadline)state.dispose(true);},500);window.__edwardCMHidden=state;
if(window.cef&&window.cef.SendMessage)window.cef.SendMessage('__edward_cm_hide|'+id,0);
})();]==]
function CM.releaseHide(restore)
    local st=CM.hide;CM.hide=nil
    if st and CM.bridge then pcall(CM.bridge.execute,'if(window.__edwardCMHidden&&window.__edwardCMHidden.id==='..st.id..')window.__edwardCMHidden.dispose('..tostring(restore==true)..');')end
end
function CM.prepareHide(owner)
    if not Prefs.hide_inventory then CM.releaseHide(false);return true end
    if not PK.mode or not PK.mode:find('/RakLua',1,true)then return false,'Не подключён локальный обработчик CEF для скрытия.'end
    local ok,why=CM.connectDOM();if not ok then return false,'Не удалось включить скрытие CEF: '..tostring(why)end
    CM.releaseHide(false);CM.hideSerial=(CM.hideSerial or 0)+1
    local id=math.floor(CM.now()*1000)%1000000000+CM.hideSerial
    local st={id=id,owner=owner,started=CM.now(),lastTouch=CM.now()};CM.hide=st
    local sent,error=CM.bridge.execute(CM.hideJS:gsub('__HIDE__',tostring(id)))
    if not sent then CM.hide=nil;return false,tostring(error)end
    while CM.hide==st and owner.active and not st.ready and CM.now()-st.started<2 do wait(25)end
    if CM.hide~=st or not owner.active then CM.releaseHide(false);return false,'Действие отменено'end
    if not st.ready then CM.releaseHide(false);return false,'CEF не подтвердил скрытие окна. Повторите действие.'end
    return true
end
function CM.hideMessage(text)
    local id=text:match('^__edward_cm_hide|(%d+)$')
    if CM.hide and tonumber(id)==CM.hide.id then CM.hide.ready=true end
end
function CM.filterHidden(text)
    local st=CM.hide;if not st or not st.ready or not PK.invOpen then return false end
    if text:find('cef.toggleServerCursor',1,true)and text:match('%[%s*true%s*,')then return true end
    if text:find('cef.hud.updateVisibleComponents',1,true)and text:gsub('%s+',''):find('[[]]',1,true)then return true end
    return false
end
function CM.stepHide()
    local st=CM.hide;if not st then return end
    if not st.owner.active then
        st.ending=st.ending or CM.now()
        if not PK.invOpen then CM.releaseHide(false);return end
        if not st.closeSent then st.closeSent=true;sendMobileCEFClose()end
        if CM.now()-st.ending>2 then CM.releaseHide(true)end
        return
    end
    if CM.now()-st.lastTouch>1 then
        st.lastTouch=CM.now()
        local ok=CM.bridge.execute('if(window.__edwardCMHidden&&window.__edwardCMHidden.id==='..st.id..')window.__edwardCMHidden.touch();')
        if not ok then st.owner.active=false;CM.releaseHide(true)end
    end
end

CM.sellProfiles=readJsonFromDisk(ROOT_DIR..'cm_sell_profiles.json')
CM.copy={armed=false,stage='idle',name=ffi.new('char[128]')}
CM.gameColors={3424921343,3430425855,3871088383,3587652863,1020739839,1020778495,1010751487,3611088127,3611066111}
for i,n in ipairs(CM.gameColors)do CM.swatches[i+1]={math.floor(n/16777216)%256/255,math.floor(n/65536)%256/255,math.floor(n/256)%256/255}end
function CM.price(raw)
    if type(raw)=='number'then return raw>0 and math.floor(raw)or nil end
    if type(raw)~='string'then return end
    local ok,decoded=pcall(function()return u8:decode(raw)end);if ok then raw=decoded end
    local s=toLowerRu(raw):gsub('{%x+}',''):gsub('%s','')
    local n=s:match('([%d%.,]+)');if not n then return end
    local factor=s:find('ккк',1,true)and 1000000000 or(s:find('кк',1,true)and 1000000 or(s:find('к',1,true)and 1000 or 1))
    if factor>1 then n=n:gsub(',','.')else n=n:gsub('[%.,]','')end
    n=tonumber(n);if not n or n<=0 then return end;return math.floor(n*factor+.5)
end
function CM.copyColor(value)
    if value==nil then return 0 end
    local n=tonumber(value);if not n then return end
    if n>=0 and n<=9 and n%1==0 then return n end
    if n<0 then n=n+4294967296 end
    for i,v in ipairs(CM.gameColors)do if n==v then return i end end
end
function CM.armCopy()
    if RunState.selling.active or RunState.buying.active or RunState.inventory_scan.active or RunState.buying_scan.active then return end
    CM.copy={armed=true,stage='waiting',started=CM.now(),name=ffi.new('char[128]'),rows={},seen={},seenCount=0}
    menu_open[0]=false
    sampAddChatMessage('{FF0000}| {FFFF00}Central Market {FFFFFF}Откройте продажу или скупку нужной лавки. После чтения появится создание конфига. {FF0000}By {00FFFF}Edward',-1)
end
function CM.captureShop(data,action)
    local st=CM.copy
    if not st.armed or type(data)~='table'or type(data.items)~='table'then return end
    local kind=tonumber(data.type);if kind~=9 and kind~=10 then return end
    if st.type and st.type~=kind then return end
    st.type=kind;st.last=CM.now();st.stage='reading'
    local expected=tonumber(data.max_slot);if expected and expected>0 and expected<=16384 then st.expected=expected end
    for _,raw in pairs(data.items)do
        local slot=tonumber(raw.slot)
        if slot and slot>=0 and slot<16384 then
            if not st.seen[slot]then st.seen[slot]=true;st.seenCount=st.seenCount+1 end
            if raw.item and tonumber(raw.item)>0 and tonumber(raw.available)~=0 then
                local value={}
                if tonumber(action)==2 and st.rows[slot]and st.rows[slot].item==raw.item then for k,v in pairs(st.rows[slot])do value[k]=v end end
                for k,v in pairs(raw)do value[k]=v end;st.rows[slot]=value
            else st.rows[slot]=nil end
        end
    end
end
function CM.copyConfig(kind)
    local st=CM.copy;local rows={};local keys={};for key in pairs(st.rows)do keys[#keys+1]=key end;table.sort(keys)
    for _,key in ipairs(keys)do
        local raw=st.rows[key];local id=tonumber(raw.item);local price=CM.price(raw.price or raw.text)
        if not price then return nil,'Не удалось прочитать цену одной из позиций. Конфиг не сохранён.'end
        local acs=CM.meta[id]and CM.meta[id].accessory or false
        local item={model_id=id,name=name_lookup[tostring(id)]or(CM.meta[id]and CM.meta[id].name)or'Без названия',amount=tonumber(raw.amount),max_amount=tonumber(raw.amount),price=price,
            quality=tonumber(raw.quality),enchant=tonumber(raw.enchant),accessory=acs,use_max=false,foreign_slot=key,price_display_only=raw.price==nil,raw_price_text=raw.text}
        if not item.amount or item.amount<1 then item.amount=nil;item.needs_amount=true end
        if kind=='buy'and acs then
            item.color_id=CM.copyColor(raw.color)
            if item.color_id==nil then item.needs_color=true end
        end
        rows[#rows+1]=item
    end
    if #rows==0 then return nil,'В лавке нет доступных товаров.'end
    return rows
end
function CM.saveCopy()
    local st=CM.copy;local name=ffi.string(st.name):match('^%s*(.-)%s*$')
    if not name or name==''then st.error='Введите название конфига.';return end
    local profiles=st.kind=='sell'and CM.sellProfiles or buy_profiles
    if profiles[name]then st.error='Такое название уже существует. Выберите другое.';return end
    local config,error=CM.copyConfig(st.kind);if not config then st.error=error;return end
    profiles[name]=config
    writeJsonToDisk(st.kind=='sell'and(ROOT_DIR..'cm_sell_profiles.json')or FILE_BUY_PROFILES,profiles)
    CM.profileKind=st.kind;selected_buy_profile=name;buy_config_modal_open[0]=true
    st.stage='idle';st.armed=false
end
function CM.stepCopy()
    local st=CM.copy
    if st.armed then
        if st.stage=='reading'and st.expected and st.seenCount>=st.expected and CM.now()-st.last>.4 then
            st.armed=false;st.stage='closing';st.closeAt=CM.now();sendMobileCEFClose()
        elseif st.stage=='reading'and CM.now()-(st.last or st.started)>18 then
            st.armed=false;st.stage='idle';menu_open[0]=true
            sampAddChatMessage('{FF0000}| {FFFF00}Central Market {FFFFFF}Копирование отменено: лавка не открыта или получены не все слоты. {FF0000}By {00FFFF}Edward',-1)
        end
    elseif st.stage=='closing'and(not PK.invOpen or CM.now()-st.closeAt>2)then st.stage='choose';menu_open[0]=true end
end
function CM.copyDialog()
    local st=CM.copy;if st.stage~='choose'and st.stage~='name'then return end
    local sw,sh=getScreenResolution();local w=math.min(sw*.86,880);local h=math.min(sh*.78,480)
    imgui.SetNextWindowPos(imgui.ImVec2(sw/2,sh/2),imgui.Cond.Always,imgui.ImVec2(.5,.5));imgui.SetNextWindowSize(imgui.ImVec2(w,h),imgui.Cond.Always)
    if imgui.Begin('##cm_copy_dialog',nil,imgui.WindowFlags.NoTitleBar+imgui.WindowFlags.NoResize+imgui.WindowFlags.NoMove)then
        imgui.PushFont(fnt_main);imgui.TextColored(Palette.accent_primary,u8'Создать конфиг из лавки');imgui.Separator()
        local n=0;for _ in pairs(st.rows)do n=n+1 end
        imgui.Text(u8('Считано позиций: '..n))
        if st.stage=='choose'then
            imgui.Text(u8(st.type==9 and'Получена продажа лавки'or'Получена скупка лавки'))
            imgui.TextWrapped(u8'Сохранить как конфиг продажи или скупки?')
            if imgui.Button(u8'Продажа',imgui.ImVec2((w-50)/2,CM.touch(76)))then st.kind='sell';st.stage='name'end
            imgui.SameLine();if imgui.Button(u8'Скупка',imgui.ImVec2((w-50)/2,CM.touch(76)))then st.kind='buy';st.stage='name'end
        else
            imgui.Text(u8(st.kind=='sell'and'Конфиг продажи'or'Конфиг скупки'))
            imgui.PushItemWidth(w-40);imgui.InputTextWithHint('##cm_copy_name',u8'Название конфига',st.name,ffi.sizeof(st.name));imgui.PopItemWidth()
            imgui.TextWrapped(u8'Копируются отображённые цены: 25.12кк = 25 120 000. Если игра округлила надпись, точная исходная цена неизвестна.')
            if st.error then imgui.TextWrapped(u8(st.error))end
            if imgui.Button(u8'Создать конфиг',imgui.ImVec2((w-50)/2,CM.touch(76)))then CM.saveCopy()end
            imgui.SameLine();if imgui.Button(u8'Назад',imgui.ImVec2((w-50)/2,CM.touch(76)))then st.stage='choose'end
        end
        if imgui.Button(u8'Отмена##cm_copy',imgui.ImVec2(w-40,CM.touch(64)))then st.stage='idle';st.armed=false end
        imgui.PopFont()
    end;imgui.End()
end

Prefs.hide_inventory=loaded_sets.hide_inventory~=false
function CM.money(value)
    local n=tonumber(value)or 0
    local s=string.format('%.0f',math.abs(n))
    return(n<0 and'-'or'')..s:reverse():gsub('(%d%d%d)','%1 '):reverse():gsub('^ ','')
end
function CM.parseNumber(s)
    s=tostring(s or''):gsub('%s','')
    if not s:match('^%d+$')then return nil end
    local n=tonumber(s);if not n or n>9007199254740991 then return nil end
    return n
end
function CM.numberField(id,buf,value,width)
    imgui.PushItemWidth(width)
    local changed=imgui.InputText(id,buf,32,imgui.InputTextFlags.CharsDecimal)
    local active=imgui.IsItemActive()
    local parsed=changed and CM.parseNumber(ffi.string(buf))or nil
    if not active then
        local p,q=imgui.GetItemRectMin(),imgui.GetItemRectMax()
        local padding=imgui.GetStyle().FramePadding
        local dl=imgui.GetWindowDrawList()
        dl:AddRectFilled(imgui.ImVec2(p.x+2,p.y+2),imgui.ImVec2(q.x-2,q.y-2),imgui.ColorConvertFloat4ToU32(imgui.GetStyle().Colors[imgui.Col.FrameBg]),CM.k(8))
        CM.text(p.x+padding.x,p.y+padding.y,CM.money(value),nil,q.x-p.x-padding.x*2)
    end
    imgui.PopItemWidth()
    return changed,parsed,active
end
Prefs.default_buy_price=math.max(1,math.min(2000000000,tonumber(loaded_sets.default_buy_price)or 1))
Prefs.default_sell_price=math.max(1,math.min(2000000000,tonumber(loaded_sets.default_sell_price)or 2000000000))
CM.defaultPriceBuffers={ffi.new('char[32]',tostring(Prefs.default_buy_price)),ffi.new('char[32]',tostring(Prefs.default_sell_price))}
function CM.priceSettings()
    imgui.TextColored(Palette.accent_primary,u8'Начальные цены новых товаров')
    for i,key in ipairs{'default_buy_price','default_sell_price'}do
        imgui.Text(u8(i==1 and'Скупка: начальная цена' or'Продажа: начальная цена'))
        local changed,n=CM.numberField('##cm_defaultprice'..i,CM.defaultPriceBuffers[i],Prefs[key],CM.k(470))
        if changed and n and n>=1 and n<=2000000000 then Prefs[key]=n;CM.prefsDirtyAt=CM.now()end
        imgui.TextColored(Palette.text_secondary,u8(CM.money(Prefs[key])..' руб.'))
    end
    imgui.TextWrapped(u8'Только для новых позиций. Цены сохранённых и скопированных товаров не меняются. Допустимо: от 1 до 2 000 000 000 руб.')
    imgui.Separator()
end
CM.history={rows={},pending={},revision=0,filter=0,query=ffi.new('char[128]'),today=ffi.new('bool[1]',false),index={},indexReady=false}
function CM.historyName(s)
    s=s:gsub('%s*%([iI][dD]:%s*%d+%)',''):gsub('^%s+',''):gsub('%s+$','')
    local prefixes={};for _,v in ipairs(QUALITY_TAGS or{})do prefixes[#prefixes+1]=v end
    table.sort(prefixes,function(a,b)return #a>#b end)
    for _,v in ipairs(prefixes)do if toLowerRu(s:sub(1,#v+1))==toLowerRu(v..' ')then return s:sub(#v+2)end end
    return s
end
function CM.parseTrade(text)
    if type(text)~='string'then return end
    text=text:gsub('{%x+}',''):gsub('^%s+','')
    if text:sub(1,12)=='[\208\155\208\176\208\178\208\186\208\176]'then local ok,v=pcall(function()return u8:decode(text)end);if ok then text=v end end
    if text:sub(1,7)~='[Лавка]'then return end
    local kind,player,body,count,total
    for _,form in ipairs{{'buy','продал Вам'},{'sell','приобрел у Вас'},{'sell','приобрёл у Вас'}}do
        player,body,count,total=text:match('^%[Лавка%]%s+(.-)%s+'..form[2]..'%s+(.+)%s+%(([%d%s]+)%s+шт%.%)%s+за%s+([%d%.%s]+)%s+руб%.')
        if player then kind=form[1];break end
    end
    if not kind then return end
    count=CM.parseNumber(count);total=CM.parseNumber(total:gsub('%.',''))
    if not count or count<1 or not total or total<0 then return end
    return{kind=kind,player=player,name=CM.historyName(body),raw_name=body,count=count,total=total,time=os.time()}
end
function CM.recordTrade(text)
    local row=CM.parseTrade(text);if not row then return end
    local h=CM.history;h.rows[#h.rows+1]=row;h.pending[#h.pending+1]=row
    if #h.rows>2000 then table.remove(h.rows,1)end
    h.revision=h.revision+1
end
function CM.flushHistory(force)
    local h=CM.history
    if CM.prefsDirtyAt and(force or CM.now()-CM.prefsDirtyAt>.7)then writeJsonToDisk(FILE_SETTINGS,Prefs);CM.prefsDirtyAt=nil end
    if not h.loaded and not force then return end
    if #h.pending==0 or(not force and CM.now()-(h.flushed or 0)<.3)then return end
    h.flushed=CM.now()
    local f=io.open(ROOT_DIR..'cm_trade_history.jsonl','ab');if not f then h.saveError=true;return end
    local written=0
    for i=1,math.min(#h.pending,force and #h.pending or 32)do
        local row=h.pending[i];local saved={}
        for key,value in pairs(row)do saved[key]=type(value)=='string'and u8(value)or value end
        local ok,line=pcall(cjson.encode,saved)
        if not ok or not f:write(line..'\n')then break end
        written=written+1
    end
    f:close();for i=1,written do table.remove(h.pending,1)end
    h.saveError=written==0
end
function CM.loadHistory()
    local h=CM.history;local loaded={};local f=io.open(ROOT_DIR..'cm_trade_history.jsonl','rb')
    if f then
        local size=f:seek('end');local start=math.max(0,size-2097152);f:seek('set',start);if start>0 then f:read('*l')end
        local n=0
        for line in f:lines()do
            local ok,row=pcall(cjson.decode,line)
            if ok and type(row)=='table'and(row.kind=='buy'or row.kind=='sell')and type(row.name)=='string'and type(row.player)=='string'and tonumber(row.count)and tonumber(row.total)and tonumber(row.time)then
                for key,value in pairs(row)do if type(value)=='string'then row[key]=u8:decode(value)end end
                loaded[#loaded+1]=row
            end
            n=n+1;if n%64==0 then wait(0)end
        end
        f:close()
    end
    for _,row in ipairs(h.rows)do loaded[#loaded+1]=row end
    while #loaded>2000 do table.remove(loaded,1)end
    h.rows=loaded;h.loaded=true;h.revision=h.revision+1
end
function CM.historyIndexStep()
    local h=CM.history;if h.indexReady or not CM.metadataReady then return end
    if not h.indexSource then h.indexSource=name_lookup end
    for i=1,80 do
        local key,value=next(h.indexSource,h.indexKey);h.indexKey=key
        if not key then
            if h.indexSource==name_lookup then h.indexSource=CM.meta else h.indexReady=true end
            return
        end
        local name=type(value)=='table'and(value.name or value.n)or value
        if type(name)=='string'and tonumber(key)then
            name=toLowerRu(CM.historyName(name));local id=tonumber(key)
            if h.index[name]==nil then h.index[name]=id elseif h.index[name]~=id then h.index[name]=false end
        end
    end
end
function CM.drawHistory(width)
    local h=CM.history;local k=CM.k
    imgui.TextColored(Palette.accent_primary,fa('clock_rotate_left')..'  '..u8'История сделок')
    for i,label in ipairs{'Все','Продажи','Покупки'}do
        if i>1 then imgui.SameLine()end
        local active=h.filter==i-1;if active then imgui.PushStyleColor(imgui.Col.Button,Palette.accent_primary)end
        if imgui.Button(u8(label)..'##cm_history'..i,imgui.ImVec2(k(190),CM.touch(62)))then h.filter=i-1 end
        if active then imgui.PopStyleColor()end
    end
    imgui.SameLine();imgui.Checkbox(u8'Сегодня',h.today)
    imgui.PushItemWidth(width-k(45));imgui.InputText('##cm_historysearch',h.query,128);imgui.PopItemWidth()
    local query=toLowerRu(u8:decode(ffi.string(h.query)));local day=h.today[0]and os.date('%Y-%m-%d')or''
    local cache=h.cache
    if not cache or cache.rev~=h.revision or cache.query~=query or cache.filter~=h.filter or cache.day~=day then
        cache={rev=h.revision,query=query,filter=h.filter,day=day,rows={},income=0,expense=0}
        for i=#h.rows,1,-1 do
            local row=h.rows[i]
            if(h.filter==0 or h.filter==1 and row.kind=='sell'or h.filter==2 and row.kind=='buy')and(day==''or os.date('%Y-%m-%d',row.time)==day)and(query==''or toLowerRu(row.name..' '..row.player):find(query,1,true))then
                cache.rows[#cache.rows+1]=row
                local key=row.kind=='sell'and'income'or'expense';cache[key]=cache[key]+row.total
            end
        end
        h.cache=cache
    end
    imgui.TextColored(Palette.accent_primary,u8('Доход: + '..CM.money(cache.income)..' руб.'));imgui.SameLine()
    imgui.TextColored(Palette.accent_danger,u8('Расход: - '..CM.money(cache.expense)..' руб.'))
    if h.saveError then imgui.TextWrapped(u8'Не удалось сохранить историю. Записи остаются в памяти; сохранение будет повторено.')end
    imgui.BeginChild('##cm_historyrows',imgui.ImVec2(0,0),false);CM.scroll('historyScroll')
    local stride=k(174);local scroll=imgui.GetScrollY();local first=math.max(1,math.floor(scroll/stride));local last=math.min(#cache.rows,first+math.ceil(imgui.GetContentRegionAvail().y/stride)+2)
    if first>1 then imgui.Dummy(imgui.ImVec2(1,(first-1)*stride))end
    for i=first,last do
        local row=cache.rows[i];local p=imgui.GetCursorScreenPos();local w=imgui.GetContentRegionAvail().x;local income=row.kind=='sell';local color=income and Palette.accent_primary or Palette.accent_danger
        local dl=imgui.GetWindowDrawList();dl:AddRectFilled(p,imgui.ImVec2(p.x+w,p.y+stride-k(10)),imgui.ColorConvertFloat4ToU32(Palette.bg_secondary),k(12))
        local id=h.index[toLowerRu(row.name)]
        if id then CM.icon({model_id=id,name=row.name},p.x+k(12),p.y+k(36),k(86))else CM.text(p.x+k(26),p.y+k(55),fa(income and'arrow_up'or'arrow_down'),color)end
        local x=p.x+k(112)
        CM.text(x,p.y+k(8),u8((income and'У вас купили: 'or'Вам продали: ')..row.name),color,w-k(130))
        CM.text(x,p.y+k(46),u8((income and'Покупатель: 'or'Продавец: ')..row.player),nil,w-k(130))
        CM.text(x,p.y+k(84),u8(CM.money(row.count)..' шт.   '..(income and'+ 'or'- ')..CM.money(row.total)..' руб.'),color,w-k(130))
        CM.text(x,p.y+k(122),os.date('%d.%m.%Y  %H:%M:%S',row.time),Palette.text_secondary,w-k(130))
        imgui.SetCursorScreenPos(imgui.ImVec2(p.x,p.y+stride));imgui.Dummy(imgui.ImVec2(1,0))
    end
    if last<#cache.rows then imgui.Dummy(imgui.ImVec2(1,(#cache.rows-last)*stride))end
    if #cache.rows==0 then imgui.TextWrapped(u8'Сделок пока нет. Здесь появятся покупки и продажи из сообщений лавки в чате.')end
    imgui.EndChild()
end

function CM.trade(isSell,width)
    local k=CM.k;local target=isSell and sell_cfg or buy_cfg;local source=isSell and stock_items or catalog_items
    local path=isSell and FILE_CFG_SELL or FILE_CFG_BUY;local search=isSell and filter_buf_sell or filter_buf_buy
    local cache=isSell and list_cache_sell or list_cache_buy;local avail=imgui.GetContentRegionAvail()
    local pad=k(20);local gap=k(18);local left=math.floor((width-2*pad-gap)*.40);local right=width-2*pad-gap-left
    local top=imgui.GetCursorPosY();local header=CM.touch(76);local footer=CM.touch(76);local bodyY=top+header+gap
    local bodyH=math.max(k(90),avail.y-header-footer-2*gap-k(8));local searchH=CM.touch(76)
    local rx=pad+left+gap
    imgui.SetCursorPos(imgui.ImVec2(pad,top+10));imgui.Text(u8(isSell and 'Мой инвентарь' or 'Каталог'))
    imgui.SetCursorPos(imgui.ImVec2(pad+left-k(190),top))
    if imgui.Button(fa('rotate')..' '..u8'Обновить',imgui.ImVec2(k(185),header))then
        if isSell then menu_open[0]=false;startInventoryScan()
        else RunState.buying_scan={active=true,stage='waiting_dialog',current_page=1,all_items={},current_dialog_id=nil};watchShopProximity(function()return RunState.buying_scan end);if lastSeenInteractPromptId then sendMarketInteract(lastSeenInteractPromptId)end;menu_open[0]=false end
    end
    imgui.SetCursorPos(imgui.ImVec2(rx,top+10));imgui.Text(u8(isSell and 'К продаже: 'or 'К скупке: ')..#target)
    imgui.SetCursorPos(imgui.ImVec2(width-pad-k(180),top))
    if imgui.Button(fa('trash')..' '..u8'Очистить',imgui.ImVec2(k(180),header))then
        for i=#target,1,-1 do table.remove(target,i)end;qty_bufs_sell={};qty_bufs_buy={};cost_bufs_sell={};cost_bufs_buy={};writeJsonToDisk(path,target)
    end
    imgui.SetCursorPos(imgui.ImVec2(pad,bodyY));imgui.PushItemWidth(left)
    imgui.PushStyleVarVec2(imgui.StyleVar.FramePadding,imgui.ImVec2(k(16),math.max(10,(searchH-imgui.GetTextLineHeight())/2)))
    imgui.InputTextWithHint('##cm_search',u8'Поиск по названию...',search,ffi.sizeof(search));imgui.PopStyleVar();imgui.PopItemWidth()
    local query=toLowerRu(u8:decode(ffi.string(search)));local rows=CM.groups(source,query,isSell,cache)
    local chosen={};for _,it in ipairs(target)do chosen[isSell and (tostring(it.model_id)..':'..tostring(it.source_slot))or tostring(it.model_id)]=true end
    imgui.SetCursorPos(imgui.ImVec2(pad,bodyY+searchH+k(8)))
    if imgui.BeginChild('##cm_source_'..tostring(isSell),imgui.ImVec2(left,math.max(10,bodyH-searchH-k(8))),false)then
        local drag=CM.scroll('sourceScroll');local stride=math.max(k(164),CM.touch(62)*2+k(16));local sy=imgui.GetScrollY();local vh=bodyH-searchH-k(8)
        local first=math.max(1,math.floor(sy/stride)+1);local last=math.min(#rows,math.ceil((sy+vh)/stride)+1)
        if first>1 then imgui.Dummy(imgui.ImVec2(1,(first-1)*stride))end
        for j=first,last do CM.drawSource(rows[j],j,isSell,target,path,chosen,drag,stride)end
        if last<#rows then imgui.Dummy(imgui.ImVec2(1,(#rows-last)*stride))end
        if #rows==0 then imgui.TextWrapped(u8'Товары не найдены. Обновите список или измените поиск.')end
    end
    imgui.EndChild()
    imgui.SetCursorPos(imgui.ImVec2(rx,bodyY))
    if imgui.BeginChild('##cm_target_'..tostring(isSell),imgui.ImVec2(right,bodyH),false)then
        CM.scroll('targetScroll');local remove
        local ab=isSell and qty_bufs_sell or qty_bufs_buy;local pb=isSell and cost_bufs_sell or cost_bufs_buy
        local padY=math.max(10,(CM.touch(64)-imgui.GetTextLineHeight())/2)
        imgui.PushStyleVarVec2(imgui.StyleVar.FramePadding,imgui.ImVec2(k(10),padY))
        for i,it in ipairs(target)do
            local acs=not isSell and CM.accessory(it);local p=imgui.GetCursorScreenPos();local w=imgui.GetContentRegionAvail().x;local h=math.max(k(246),k(162)+CM.touch(64)+k(12))
            if p.y+h>=imgui.GetWindowPos().y and p.y<=imgui.GetWindowPos().y+bodyH then
                local dl=imgui.GetWindowDrawList();dl:AddRectFilled(p,imgui.ImVec2(p.x+w,p.y+h),imgui.ColorConvertFloat4ToU32(Palette.bg_secondary),k(12))
                CM.icon(it,p.x+k(12),p.y+k(28),k(70));CM.text(p.x+k(100),p.y+k(10),u8(CM.displayName(it)),nil,w-k(isSell and 230 or 170))
                if CM.isUserLocked(it,isSell)then CM.text(p.x+k(100),p.y+k(48),u8'Заблокировано вами',Palette.accent_danger,w-k(150))
                elseif isSell then
                    if not CM.badges(it,p.x+k(100),p.y+k(48),w-k(230))then
                        CM.text(p.x+k(100),p.y+k(48),u8(it.source_slot~=nil and '1 слот'or'Подходящие слоты'),Palette.text_secondary,w-k(230))
                    end
                end
                if isSell then
                    imgui.SetCursorScreenPos(imgui.ImVec2(p.x+w-k(118),p.y+k(4)))
                    if imgui.Button(fa(CM.isUserLocked(it,isSell)and'lock'or'lock_open')..'##cm_tgtlock'..i,imgui.ImVec2(k(52),CM.touch(56)))then CM.toggleLock(it,isSell)end
                end
                imgui.SetCursorScreenPos(imgui.ImVec2(p.x+w-k(58),p.y+k(4)))
                if imgui.Button(fa('xmark')..'##cm_rm'..i,imgui.ImVec2(k(52),CM.touch(56)))then remove=i end
                local x=p.x+k(100);local y=p.y+k(86);local fw=math.max(k(75),(w-k(122))*.5)
                CM.text(x,y,u8(acs and 'Цвет аксессуара'or 'Количество'),Palette.text_secondary)
                CM.text(x+fw,y,u8'Цена за шт.',Palette.text_secondary)
                imgui.SetCursorScreenPos(imgui.ImVec2(x,y+k(34)))
                if acs then
                    local c=CM.color(it);local a=CM.swatches[c+1]or CM.swatches[1]
                    imgui.PushStyleColor(imgui.Col.Button,imgui.ImVec4(a[1]*.45,a[2]*.45,a[3]*.45,1))
                    if imgui.Button(u8(it.needs_color and'Выберите цвет'or(CM.colorNames[c+1]or('Цвет '..c)))..'##cm_color'..i,imgui.ImVec2(fw-k(10),CM.touch(64)))then CM.selectedColor={item=it,path=path,target=target};imgui.OpenPopup('##cm_colors')end
                    imgui.PopStyleColor()
                else
                    if not ab[i]then ab[i]=ffi.new('char[32]',tostring(it.amount or 1))end
                    local changed,n=CM.numberField('##cm_amount'..i,ab[i],it.amount or 1,fw-k(isSell and 92 or 10))
                    if changed then
                        it.amount=n or 0;it.needs_amount=nil;if isSell then it.use_max=false end;writeJsonToDisk(path,target)
                    end
                    if isSell then
                        imgui.SameLine();local was=it.use_max
                        if was then imgui.PushStyleColor(imgui.Col.Button,Palette.accent_primary)end
                        if imgui.Button(u8'Макс.'..'##cm_max'..i,imgui.ImVec2(k(76),CM.touch(64)))then it.use_max=not was;if it.use_max and it.max_amount then it.amount=it.max_amount;ab[i]=ffi.new('char[32]',tostring(it.amount))end;writeJsonToDisk(path,target)end
                        if was then imgui.PopStyleColor()end
                    end
                end
                if not pb[i]then pb[i]=ffi.new('char[32]',tostring(it.price or 0))end
                imgui.SetCursorScreenPos(imgui.ImVec2(x+fw,y+k(34)))
                local changed,n=CM.numberField('##cm_price'..i,pb[i],it.price or 0,fw-k(10))
                if changed then it.price=n or 0;writeJsonToDisk(path,target)end
                CM.text(x,y+k(42)+CM.touch(64),u8((acs and 'Цвет выбран' or(CM.money(it.amount or 0)..' шт.'))..' / '..CM.money(it.price or 0)..' руб.'),Palette.text_secondary,w-k(120))
            end
            imgui.SetCursorScreenPos(imgui.ImVec2(p.x,p.y+h+k(12)));imgui.Dummy(imgui.ImVec2(1,0))
        end
        imgui.PopStyleVar()
        if remove then table.remove(target,remove);qty_bufs_sell={};qty_bufs_buy={};cost_bufs_sell={};cost_bufs_buy={};writeJsonToDisk(path,target)end
        if #target==0 then imgui.TextWrapped(u8'Нажмите «+» рядом с нужным предметом слева.')end
        if imgui.BeginPopup('##cm_colors')then
            imgui.Text(u8'Цвет аксессуара');imgui.Separator()
            for id=0,9 do
                if id%2==1 then imgui.SameLine()end
                local pos=imgui.GetCursorScreenPos();local c=CM.swatches[id+1];local size=imgui.ImVec2(k(300),CM.touch(76))
                imgui.InvisibleButton('##pickcolor'..id,size)
                local dl=imgui.GetWindowDrawList();local r=k(13);local cx=pos.x+k(24);local cy=pos.y+size.y/2
                dl:AddCircleFilled(imgui.ImVec2(cx,cy),r,imgui.ColorConvertFloat4ToU32(imgui.ImVec4(c[1],c[2],c[3],1)))
                if id==0 then dl:AddLine(imgui.ImVec2(cx-r,cy+r),imgui.ImVec2(cx+r,cy-r),0xffffffff,2)end
                CM.text(pos.x+k(48),pos.y+(size.y-imgui.GetTextLineHeight())/2,u8(CM.colorNames[id+1]))
                local sel=CM.selectedColor
                if sel and CM.color(sel.item)==id then dl:AddRect(pos,imgui.ImVec2(pos.x+size.x,pos.y+size.y),imgui.ColorConvertFloat4ToU32(Palette.accent_primary),k(8),15,2)end
                if imgui.IsItemClicked()and sel then sel.item.color_id=id;sel.item.needs_color=nil;writeJsonToDisk(sel.path,sel.target);imgui.CloseCurrentPopup()end
            end
            imgui.EndPopup()
        end
    end
    imgui.EndChild()
    local fy=bodyY+bodyH+gap;imgui.SetCursorPos(imgui.ImVec2(pad,fy+k(10)))
    imgui.TextColored(Palette.text_secondary,u8('Лавка: '..Prefs.shop_name))
    local total=0;for _,it in ipairs(target)do if not CM.isUserLocked(it,isSell)then total=total+(tonumber(it.price)or 0)*(not isSell and CM.accessory(it)and 1 or (isSell and it.use_max and tonumber(it.max_amount))or tonumber(it.amount)or 0)end end
    imgui.SetCursorPos(imgui.ImVec2(rx,fy+k(10)));imgui.Text(u8('Итого: '..formatCash(total)..' руб'))
    imgui.SetCursorPos(imgui.ImVec2(width-pad-k(390),fy));imgui.PushStyleColor(imgui.Col.Button,Palette.accent_primary);imgui.PushStyleColor(imgui.Col.Text,Palette.bg_main)
    local state=isSell and RunState.selling or RunState.buying
    if imgui.Button(u8(state.active and 'Остановить'or(isSell and 'Выставить на продажу'or 'Начать скупку')),imgui.ImVec2(k(390),footer))then if state.active then state.active=false else CM.start(isSell)end end
    imgui.PopStyleColor(2);imgui.SetCursorPosY(fy+footer)
end

function CM.connectDOM()
 if CM.bridge then return true end
 local ok,value=pcall(function()return(function()
local M={}

function M.new()

    local ffi=require 'ffi'

    local env=require 'android.jnienv'

    local jni=require 'android.jni-raw'

    local receiver,method

    local function checked(value,label)

        if env.ExceptionCheck()~=0 then env.ExceptionClear();error(label..': Java exception')end

        if value==nil or value==ffi.NULL then error(label..': unavailable')end

        return value

    end

    local function connect()

        if receiver then return end

        local refs={}

        local function ref(v,label)v=checked(v,label);refs[#refs+1]=v;return v end

        local ok,why=pcall(function()

            local activity=checked(jni.activity,'Activity')

            local cls=ref(env.GetObjectClass(activity),'Activity class')

            local field=checked(env.GetFieldID(cls,'webView','Lbc6;'),'GTASA.webView Lbc6;')

            local view=ref(env.GetObjectField(activity,field),'WebView controller')

            local vc=ref(env.GetObjectClass(view),'Controller class')

            local found=checked(env.GetMethodID(vc,'e','(Ljava/lang/String;Ljava/lang/Long;)V'),'UI JavaScript method')

            receiver=checked(env.NewGlobalRef(view),'Controller reference');method=found

        end)

        for i=#refs,1,-1 do pcall(env.DeleteLocalRef,refs[i])end

        if not ok then error(why)end

    end

    local api={}

    function api.execute(code)

        local ok,why=pcall(function()

            connect()

            local text=checked(env.NewStringUTF(code),'JavaScript string')

            local called,problem=pcall(function()

                local args=ffi.new('jvalue[2]')

                args[0].l=text;args[1].l=ffi.NULL

                env.CallVoidMethodA(receiver,method,args)

                if env.ExceptionCheck()~=0 then env.ExceptionClear();error('JavaScript dispatch: Java exception')end

            end)

            env.DeleteLocalRef(text)

            if not called then error(problem)end

        end)

        return ok,why

    end

    function api.close()

        if receiver then pcall(env.DeleteGlobalRef,receiver);receiver=nil;method=nil end

    end

    return api

end

return M
end)().new()end)
 if ok then CM.bridge=value;return true end
 return false,tostring(value)
end

CM.domJS=[==[
(function(){
'use strict';
var id=__REQUEST__, started=Date.now(), previous='', stable=0, finished=false, timer=null;
if(window.__edwardCMReader)window.__edwardCMReader.dispose();
var api={id:id,dispose:function(){finished=true;clearInterval(timer);if(window.__edwardCMReader===api)delete window.__edwardCMReader;}};
window.__edwardCMReader=api;
function send(value){
 if(finished)return;
 if(!window.cef||typeof window.cef.SendMessage!=='function'){api.dispose();return;}
 var text=JSON.stringify(value), bytes=new TextEncoder().encode(text), hex='';
 for(var i=0;i<bytes.length;i++)hex+=bytes[i].toString(16).padStart(2,'0');
 var total=Math.ceil(hex.length/850);
 if(total>512){api.dispose();return;}
 finished=true;clearInterval(timer);
 var n=0;
 function flush(){
  if(window.__edwardCMReader!==api)return;
  for(var i=0;i<4&&n<total;i++,n++)window.cef.SendMessage('__edward_cm_dom|'+id+'|'+(n+1)+'|'+total+'|'+hex.slice(n*850,(n+1)*850),0);
  if(n<total)setTimeout(flush,20);
 }
 flush();
}
function snapshot(){
 var expected=__EDWARD_SLOTS__;
 var slots=Array.from(document.querySelectorAll('.inventory-main .inventory-grid__grid')).find(function(g){
  return g.getClientRects().length&&(!expected||g.querySelectorAll(':scope > .inventory-item-hoc').length===expected);
 });
 if(!slots)return null;
 var grid=slots.closest('.inventory-grid')||slots.parentElement;
 var search=grid.querySelector('.inventory-search__search-field');
 if(search&&search.value.trim())return {error:'search'};
 var cells=slots.querySelectorAll(':scope > .inventory-item-hoc');if(!cells.length)return null;
 var items=[];
 for(var slot=0;slot<cells.length;slot++){
  var item=cells[slot].querySelector('.inventory-item');if(!item)continue;
  var image=item.querySelector('.inventory-item__image');
  if(!image)continue;
  var alt=(image.getAttribute('alt')||'').match(/^ID:\s*(\d+)$/i);
  var src=(image.getAttribute('src')||'').split(/[?#]/)[0].split('/').pop().match(/^(\d+)/);
  var itemId=Number((alt||src||[])[1]);if(!Number.isSafeInteger(itemId)||itemId<=0)return null;
  var label=item.querySelector('.inventory-item__amount');var text=label?label.textContent.trim():'';
  var compact=text.replace(/\s/g,'');var digits=/^\d{1,3}(?:[.,]\d{3})+$/.test(compact)?compact.replace(/[.,]/g,''):compact;
  var value=/^\d+$/.test(digits)?Number(digits):0;
  var accessory=!!item.querySelector('.inventory-item__activity-icon.icon-type-accessories');
  var upgrade=compact.match(/^\+(\d+)$/);
  var row={slot:slot,id:itemId,amount:accessory?1:(value||1),accessory:accessory,label:text.slice(0,120),source:value&&!accessory?'dom_count':'dom_single'};
  var plate=text.trim().match(/^([A-Z0-9]{5,10})\s+(\d{2,3})\s+RUS(?:\s|$)/i);
  if(plate)row.plate=plate[1].toUpperCase()+' '+plate[2]+' RUS';
  var charge=text.match(/\u0417\u0430\u0440\u044f\u0434\s*:?\s*(\d{1,3})\s*%/i);
  if(charge&&Number(charge[1])<=100)row.charge=Number(charge[1]);
  for(var field of ['quality','enchant']){
   var attr='data-'+field;
   var node=item.hasAttribute(attr)?item:item.querySelector('['+attr+']');
   if(node&&/^\d{1,5}$/.test(node.getAttribute(attr)))row[field]=Number(node.getAttribute(attr));
  }
  if(upgrade)row.enchant=Number(upgrade[1]);
  if(row.enchant==null){
   var levels=new Set();
   function readLevel(v,numeric){
    var str=String(v||'').trim().replace(/^["']|["']$/g,'').trim();
    var m=str.match(/^\+\s*(\d{1,3})$/) || (numeric&&str.match(/^(\d{1,3})$/));
    if(m)levels.add(Number(m[1]));
   }
   var nodes=cells[slot].querySelectorAll('[data-enchant],[data-sharpening],[class*="enchant"],[class*="sharpen"],[class*="upgrade"],[class*="improvement"],[class*="enhance"]');
   for(var node of nodes){
    var cls=node.getAttribute('class')||'';
    var explicit=/enchant|sharpen/i.test(cls);
    readLevel(node.getAttribute('data-enchant'),true);
    readLevel(node.getAttribute('data-sharpening'),true);
    readLevel(node.textContent,explicit);
    var suffix=cls.match(/(?:enchant|sharpen)(?:ment|ing)?[-_]+(?:level[-_]+)?(\d{1,3})(?:\s|$)/i);
    if(suffix)readLevel(suffix[1],true);
    for(var side of ['::before','::after'])readLevel(getComputedStyle(node,side).content,explicit);
   }
   if(!text||accessory){
    for(var target of [cells[slot],item,image,label])if(target){
     for(var side of ['::before','::after'])readLevel(getComputedStyle(target,side).content,false);
    }
   }
   if(levels.size===1)row.enchant=levels.values().next().value;
  }
  if(/^\d+:\d{2}:\d{2}$/.test(compact)||/^\d+\s*(?:\u0434|d)/i.test(text))row.timed=true;
  row.blocked=item.matches('[aria-disabled="true"], .inventory-item--disabled, .inventory-item--blackout');
  items.push(row);
 }
 if(items.length<__CM_OCCUPIED__)return null;
 return {slots:cells.length,items:items};
}
function poll(){
 if(finished)return;
 if(Date.now()-started>10000){send({error:'timeout'});return;}
 var value=snapshot();if(!value)return;
 var current=JSON.stringify(value);
 if(current!==previous){previous=current;stable=Date.now();return;}
 if(Date.now()-stable>=150)send(value);
}
timer=setInterval(poll,80);poll();
})();

]==]

function CM.readClientMessage(bs)
    if type(raknetBitStreamGetReadOffset)~='function'or type(raknetBitStreamSetReadOffset)~='function'then return end
    local offset=raknetBitStreamGetReadOffset(bs)
    local ok,text=pcall(function()
        raknetBitStreamResetReadPointer(bs)
        if raknetBitStreamReadInt8(bs)%256~=220 or raknetBitStreamReadInt8(bs)%256~=18 then return end
        local n=raknetBitStreamReadInt16(bs);if n<0 then n=n+65536 end
        if n<1 or n>32767 or n+4>raknetBitStreamGetNumberOfBytesUsed(bs)then return end
        return raknetBitStreamReadString(bs,n)
    end)
    raknetBitStreamSetReadOffset(bs,offset)
    if ok then return text end
end
function CM.domMessage(text)
    local id,part,total,hex=text:match('^__edward_cm_dom|(%d+)|(%d+)|(%d+)|([%x]+)$')
    local st=CM.dom
    if not id or not st or tonumber(id)~=st.id or not (st.owner or RunState.inventory_scan).active then return end
    part,total=tonumber(part),tonumber(total)
    if total<1 or total>512 or part<1 or part>total or #hex>850 or #hex%2~=0 then st.error='Повреждён ответ интерфейса';return end
    if st.total and st.total~=total then st.error='Изменилось число частей ответа';return end
    if st.parts[part] then return end
    st.total=total;st.parts[part]=hex
    st.received=(st.received or 0)+1
    if st.received==total then st.payload=table.concat(st.parts)end
end
function CM.applyDOM(result,owner)
    if type(result)~='table'then return false,'Неверный ответ интерфейса' end
    if result.error then
        local errors={search='Очистите поиск в игровом инвентаре и повторите обновление.',timeout='Интерфейс инвентаря не подготовился за 10 секунд.'}
        return false,errors[result.error]or('Ошибка интерфейса: '..tostring(result.error))
    end
    local slots=tonumber(result.slots)
    if not slots or slots<1 or slots>16384 or type(result.items)~='table'then return false,'Не найден список слотов в интерфейсе.'end
    local state=owner or RunState.inventory_scan
    if state.expectedSlots and slots~=state.expectedSlots then return false,'Размер списка CEF не совпадает с инвентарём. Повторите обновление.'end
    local inv=CM.inventory or {slots={},observed={},count=0};local seen={}
    for _,it in ipairs(result.items)do
        local slot,id,amount=tonumber(it.slot),tonumber(it.id),tonumber(it.amount)
        if not slot or slot<0 or slot>=slots or slot%1~=0 or seen[slot]or not id or id<1 or id%1~=0 or not amount or amount<1 or amount%1~=0 or amount>2147483647 then return false,'Некорректные данные слота CEF.'end
        local old=inv.slots[slot]
        if inv.observed[slot]and(not old or tonumber(old.item)~=id)then return false,'Предметы изменились во время чтения. Повторите обновление.'end
        classifyLabel(it,old and old.quality)
        seen[slot]=it
    end
    for slot,raw in pairs(inv.slots)do if slot<slots and not seen[slot]then return false,'CEF ещё не отобразил все предметы. Повторите обновление.'end end
    for slot,it in pairs(seen)do
        local raw=inv.slots[slot]or{slot=slot,item=it.id,available=1}
        raw.accessory=it.accessory==true
        if not owner or it.source=='dom_quality' or (not raw.amount and (it.source=='dom_count' or it.accessory)) then
            raw.amount=it.amount;raw.amount_source=it.source or 'dom'
        end
        raw.plate=it.plate;raw.charge=tonumber(it.charge);raw.dom_text=it.label;raw.dom_blocked=it.blocked==true;raw.dom_timed=it.timed==true
        if tonumber(it.quality)then raw.quality=tonumber(it.quality)end
        if tonumber(it.enchant)then raw.enchant=tonumber(it.enchant)end
        inv.slots[slot]=raw
    end
    inv.maxSlots=slots;CM.inventory=inv;CM.inventoryRevision=(CM.inventoryRevision or 0)+1
    state.domComplete=true
    return true
end
function CM.pollDOM()
    local st=CM.dom
    if not st then return end
    if st.owner then
        if not st.owner.active or st.owner~=RunState.selling then CM.stopDOM()end
        return
    end
    if not RunState.inventory_scan.active then CM.stopDOM();return end
    if st.applied then return end
    if st.error then CM.fail(RunState.inventory_scan,st.error);return end
    if st.payload and not st.result then
        local raw=st.payload:gsub('..',function(h)return string.char(tonumber(h,16))end)
        local ok,result=pcall(cjson.decode,raw)
        if not ok then CM.fail(RunState.inventory_scan,'Не удалось прочитать ответ CEF.');return end
        st.result=result;st.payload=nil
    end
    if st.result and(st.result.error or RunState.inventory_scan.complete or not RunState.inventory_scan.expectedSlots)then
        local ok,why=CM.applyDOM(st.result)
        if ok then st.applied=true else CM.fail(RunState.inventory_scan,why)end
    elseif CM.now()-st.started>12 then CM.fail(RunState.inventory_scan,'CEF не вернул количество предметов за 12 секунд. Повторите обновление.')end
end
function CM.stopDOM()
    local st=CM.dom;CM.dom=nil
    if st and CM.bridge then pcall(CM.bridge.execute,'if(window.__edwardCMReader&&window.__edwardCMReader.id==='..st.id..'){window.__edwardCMReader.dispose();}')end
end
function CM.beginDOM(owner)
    if not PK.mode or not PK.mode:find('/RakLua',1,true)then return false,'Для локального чтения CEF нужен работающий обработчик RakLua.'end
    CM.stopDOM()
    local ok,why=CM.connectDOM();if not ok then return false,'Не удалось подключиться к WebView: '..tostring(why)end
    CM.domSerial=(CM.domSerial or 0)+1
    local id=math.floor(CM.now()*1000)%1000000000+CM.domSerial
    CM.dom={owner=owner,id=id,parts={},started=CM.now()}
    local code=CM.domJS:gsub('__REQUEST__',tostring(id)):gsub('__EDWARD_SLOTS__',tostring(tonumber(owner and owner.expectedSlots) or 0))
    local occupied=0
    for _ in pairs(CM.inventory.slots)do occupied=occupied+1 end
    code=code:gsub('__CM_OCCUPIED__',tostring(occupied))
    local sent,error=CM.bridge.execute(code)
    if not sent then CM.dom=nil;return false,'Не удалось запустить чтение CEF: '..tostring(error)end
    return true
end

CM.tradeTimeout=45
function CM.tradeText(text)
    return toLowerRu(stripColorTags(text or ''))
end
function CM.withoutItemName(text,item)
    local name=item and CM.tradeText(item.name)
    if not name or name==''then return text end
    local out={};local pos=1
    while true do
        local a,b=text:find(name,pos,true)
        if not a then out[#out+1]=text:sub(pos);break end
        out[#out+1]=text:sub(pos,a-1);out[#out+1]=' ';pos=b+1
    end
    return table.concat(out)
end
function CM.tradeFields(item,text)
    local t=CM.withoutItemName(CM.tradeText(text),item)
    local a=t:find('введите',1,true);local b=t:find('укажите',1,true)
    local start=a and b and math.min(a,b)or a or b
    if start then
        t=t:sub(start)
        local stop=t:find('описание:',1,true) or t:find('название:',1,true)
        if stop then t=t:sub(1,stop-1)end
    end
    t=t:gsub('кол%-во','количество')
    local example=t:find('пример:',1,true)
    if example then t=t:sub(1,example-1)end
    local fields={}
    local words={['количество']='quantity',['количества']='quantity',['количестве']='quantity',['количеством']='quantity',['число']='quantity',['сколько']='quantity',
        ['цена']='cost',['цену']='cost',['цене']='cost',['ценой']='cost',['цены']='cost',['стоимость']='cost',['стоимости']='cost',
        ['цвет']='color',['цвета']='color',['цвету']='color',['цветом']='color'}
    for pos,word in t:gmatch('()([%a\192-\255]+)')do
        local field=words[word]
        if field and not fields[field]then fields[field]=pos end
    end
    return fields
end
function CM.tradeError(text)
    local t=CM.tradeText(text)
    return t:find('некоррект',1,true) or t:find('неверн',1,true)
        or t:find('недопустим',1,true) or t:find('нельзя',1,true)
        or t:find('недостаточно',1,true) or t:find('ошибка',1,true)
        or t:find('не можете',1,true) or t:find('не удалось',1,true)
end
function CM.tradePayload(kind,item,text)
    local full=CM.tradeText(text)
    local fields=CM.tradeFields(item,text)
    local price=tonumber(item.price)
    if not price or price~=price or price%1~=0 or price<1 or price>2000000000 then return nil,'Цена должна быть целым числом от 1 до 2 000 000 000.' end
    local quantity,color,cost=fields.quantity,fields.color,fields.cost
    if not cost then return nil,'Неизвестный формат окна: цена не запрашивается.' end
    if color then
        if kind~='buy' then return nil,'Неожиданное окно выбора цвета при продаже.' end
        local c=tonumber(item.color_id)
        if c==nil and CM.accessory(item)then c=tonumber(item.amount)or 0 end
        c=c or 0
        if c%1~=0 or c<0 or c>9 then return nil,'Цвет аксессуара должен быть от 0 до 9.' end
        if quantity then return nil,'Неизвестный формат окна: одновременно запрошены количество и цвет.' end
        return color<cost and string.format('%d,%d',c,price)or string.format('%d,%d',price,c)
    end
    if not quantity and full:find('через запятую',1,true) then
        if full:find('штук',1,true) or full:find(' шт',1,true) then quantity=full:find('штук',1,true) or full:find(' шт',1,true)
        else return nil,'Не удалось определить порядок полей. Проверьте окно лавки.' end
    end
    if quantity then
        local amount=tonumber(item.amount)
        if kind=='sell' and item.use_max then amount=tonumber(item.max_amount) end
        if kind=='sell' and item.use_max then
            local plain=full:gsub('\160',' ')
            local digits='(%d[%d ]*)'
            local max=plain:match('выставить%s*'..digits..'%s*шт') or plain:match('стаке:%s*'..digits)
                or plain:match('доступное количество%s*:?%s*'..digits) or plain:match('максимальное количество%s*:?%s*'..digits)
                or plain:match('доступно%s*:?%s*'..digits..'%s*шт') or plain:match('до%s+'..digits..'%s*шт')
                or plain:match('у вас%s*:?%s*'..digits..'%s*шт')
            if max then max=tonumber((max:gsub(' ',''))) end
            if max then amount=math.min(amount or tonumber(max),tonumber(max))end
        end
        if not amount or amount~=amount or amount%1~=0 or amount<1 then return nil,'Не получено корректное количество текущего предмета.' end
        return quantity<cost and string.format('%d,%d',amount,price)or string.format('%d,%d',price,amount)
    end
    return string.format('%d',price)
end
function CM.tradeReply(st,id,button,index,input,nextStage)
    if st.pendingReply then return end
    local dialog=CM.tradeDialog
    local item=st.current_item
    st.pendingReply=true
    local function send()
        if not st.active or st.current_item~=item or CM.tradeDialog~=dialog then st.pendingReply=nil;return end
        if st~=RunState.buying and st~=RunState.selling then st.pendingReply=nil;return end
        st.pendingReply=nil;st.stage=nextStage;st.stageAt=CM.now();st.progress=(st.progress or 0)+1
        if nextStage=='waiting_result'then st.submittedAt=CM.now()end

        sampSendDialogResponse(id,button,index,input)
    end
    local delay=math.max(100,tonumber(Prefs.dialog_delay)or 0)
    lua_thread.create(function()wait(delay);send()end)
end
function CM.tradeConfirmed(st)
    if not st.active or st.stage~='waiting_result'then return end

    st.completed=(st.completed or 0)+1;st.progress=(st.progress or 0)+1
    if st==RunState.selling then st.stage='next_item';return end
    st.current_idx=st.current_idx+1
    if st.current_idx>st.total then st.stage='closing'
    else st.current_item=st.config[st.current_idx];st.stage='waiting_search_menu'end
end
function CM.tradeDialogEvent(id,style,title,b1,b2,text)
    local st=RunState.buying.active and RunState.buying or RunState.selling.active and RunState.selling
    if not st then CM.tradeDialog=nil;return end
    local sig=tostring(id)..':'..tostring(style)..':'..title..':'..text
    if st.pendingReply and CM.tradeDialog and CM.tradeDialog.sig==sig then return false end

    CM.tradeDialog={id=id,sig=sig}
    if st.pendingReply then CM.fail(st,'Окно лавки изменилось до отправки ответа. Выставление остановлено.');return end
    local t=CM.tradeText(text);local caption=CM.tradeText(title)
    local management=(style==2 or style==4 or style==5)and(id==9 or caption:find('управление лавкой',1,true))
    local search=(style==2 or style==4 or style==5)and(id==10 or id==801 or caption:find('скупка:',1,true))
    local input=style==1 or style==3
    local expected=input and ((st.stage=='waiting_input' and id==240) or
        (st.stage=='waiting_amount_price' and id==11) or (st.stage=='waiting_search_input' and id==909))
    local body=CM.withoutItemName(t,st.current_item)
    local prompt=input and (body:find('введите',1,true) or body:find('укажите',1,true))
    local rejected=CM.tradeError(caption) or body:find('^ошибка') or body:find('^неверн') or body:find('^некоррект')
    local card=st.stage=='waiting_input' and style==0 and (caption:find('информац',1,true) or t:find('название:',1,true))
    if not card and not management and not search and (rejected or (expected and not prompt and CM.tradeError(body) and not body:find('название:',1,true)) or (not expected and not prompt and CM.tradeError(body)))then
        CM.fail(st,'Сервер отклонил '..tostring(st.current_item and st.current_item.name or 'действие')..'. Проверьте окно сервера.');return
    end
    if card then
        CM.fail(st,'Открылась карточка предмета. Проверьте режим продажи и слот '..tostring(st.clickedSlot.slot)..'.')
        return
    end
    if st.stage=='waiting_result' then
        if (st==RunState.buying and(search or management))or(st==RunState.selling and management)then
            CM.tradeConfirmed(st)
            if st==RunState.buying and management and st.stage~='closing'then st.stage='waiting_dialog'end
        elseif input then CM.fail(st,'Сервер повторно запросил данные для '..tostring(st.current_item and st.current_item.name or 'товара')..'. Следующий предмет не отправлен.');return
        else return end
    end
    if st.stage=='closing'then
        if management then st.active=false;st.stage='done';menu_open[0]=true;sampAddChatMessage('{FF0000}| {FFFF00}Central Market {FFFFFF}Выставление завершено: '..tostring(st.completed or 0)..' товаров.',-1)end
        if management or search then sampSendDialogResponse(id,0,0,'');return false end
        return
    end
    if st.stage=='waiting_dialog'and management then
        local wanted=st==RunState.buying and 'выставить товар на скупку'or'выставить товар на продажу'
        local index=style==5 and -1 or 0;local found
        for line in text:gmatch('[^\r\n]+')do if CM.tradeText(line):find(wanted,1,true)then found=index;break end;index=index+1 end
        if not found or found<0 then CM.fail(st,'Не найден пункт «'..wanted..'».');return end
        if st==RunState.buying then
            st.current_item=st.config[st.current_idx];CM.tradeReply(st,id,1,found,'','waiting_search_menu')
        else
            st.available_items={};st.last_packet_time=0;CM.inventory={slots={},observed={},count=0,saleOnly=true};CM.tradeReply(st,id,1,found,'','waiting_cef_data')
        end
        return false
    end
    if st==RunState.buying then
        if st.stage=='waiting_search_menu'and search then
            local row=style==5 and -1 or 0
            local choice
            for line in text:gmatch('[^\r\n]+')do
                local label=CM.tradeText(line)
                if row>=0 and not label:find('категор',1,true) and (label:find('поиск',1,true) or label:find('найти',1,true))then choice=row;break end
                row=row+1
            end
            if not choice and CM.tradeText(text):find('категор',1,true)then CM.fail(st,'Не найден поиск предмета.');return end
            CM.tradeReply(st,id,1,choice or 0,'','waiting_search_input');return false
        end
        if st.stage=='waiting_search_input'and input and(id==909 or t:find('название',1,true)or t:find('индекс',1,true))then
            local it=st.current_item;local itemId=it.model_id or it.index
            if not itemId then CM.fail(st,'Не найден ID товара '..tostring(it.name)..'. Обновите каталог.');return end
            CM.tradeReply(st,id,1,0,tostring(itemId),'waiting_amount_price');return false
        end
        if st.stage=='waiting_amount_price'and input and(id==11 or t:find('цен',1,true))then
            local payload,why=CM.tradePayload('buy',st.current_item,text)
            if not payload then CM.fail(st,why);return end
            CM.tradeReply(st,id,1,0,payload,'waiting_result');return false
        end
    elseif st.stage=='waiting_input'and input and(id==240 or t:find('цен',1,true))then
        local payload,why=CM.tradePayload('sell',st.current_item,text)
        if not payload then CM.fail(st,why);return end
        CM.tradeReply(st,id,1,0,payload,'waiting_result');return false
    end
end
function CM.tradeInventory(data)
    local st=RunState.selling
    if not st.active or st.stage~='waiting_result'or tonumber(data.type)~=1 or type(data.items)~='table'then return end
    local before=st.clickedSlot
    if not before then return end
    for _,raw in pairs(data.items)do
        if tonumber(raw.slot)==tonumber(before.slot)then
            for _,key in ipairs{'item','amount','available','blackout','is_use','hold'}do
                if raw[key]~=nil and before[key]~=nil and tostring(raw[key])~=tostring(before[key])then CM.tradeConfirmed(st);return end
            end
        end
    end
end
function CM.tradeMessage(text)
    local st=RunState.buying.active and RunState.buying or RunState.selling.active and RunState.selling
    if not st then return end
    local t=CM.tradeText(text)

    if t:match('^%[%d+:%d+:%d+%]')or t:find('говорит:',1,true)then return end
    if CM.tradeError(text)and(t:find('цен',1,true)or t:find('цвет',1,true)or t:find('предмет',1,true)or t:find('товар',1,true))then
        CM.fail(st,'Сервер: '..stripColorTags(text))
    end
end

imgui.OnInitialize(function()
    local io = imgui.GetIO()
    io.IniFilename = nil
    
    local style = imgui.GetStyle()
    style.WindowRounding    = 16.0
    style.ChildRounding     = 12.0
    style.FrameRounding     = 12.0
    style.ScrollbarSize     = 26.0
    style.ScrollbarRounding = 10.0
    style.WindowPadding     = imgui.ImVec2(0, 0)
    style.ItemSpacing       = imgui.ImVec2(10, 10)
    style.FramePadding       = imgui.ImVec2(10, 8)

    style.Colors[imgui.Col.WindowBg]             = Palette.bg_main
    style.Colors[imgui.Col.ChildBg]              = Palette.bg_secondary
    style.Colors[imgui.Col.Text]                 = Palette.text_primary
    style.Colors[imgui.Col.TextDisabled]         = Palette.text_secondary
    style.Colors[imgui.Col.Border]               = Palette.border
    style.Colors[imgui.Col.ScrollbarBg]          = imgui.ImVec4(0,0,0,0)
    style.Colors[imgui.Col.ScrollbarGrab]        = Palette.bg_tertiary
    style.Colors[imgui.Col.ScrollbarGrabHovered] = Palette.bg_tertiary
    style.Colors[imgui.Col.ScrollbarGrabActive]  = Palette.accent_primary

    style.Colors[imgui.Col.Button] = CM.rgba(24,52,61)
    style.Colors[imgui.Col.ButtonHovered] = CM.rgba(30,86,96)
    style.Colors[imgui.Col.ButtonActive] = CM.rgba(28,112,124)
    style.Colors[imgui.Col.FrameBg] = CM.rgba(20,35,46)
    style.Colors[imgui.Col.FrameBgHovered] = CM.rgba(27,58,68)
    style.Colors[imgui.Col.FrameBgActive] = CM.rgba(27,72,81)
    style.Colors[imgui.Col.Header] = CM.rgba(24,65,74)
    style.Colors[imgui.Col.HeaderHovered] = CM.rgba(30,86,96)
    style.Colors[imgui.Col.HeaderActive] = CM.rgba(28,112,124)
    style.Colors[imgui.Col.CheckMark] = Palette.accent_primary
    style.Colors[imgui.Col.SliderGrab] = Palette.accent_primary
    style.Colors[imgui.Col.SliderGrabActive] = Palette.accent_primary
    style.Colors[imgui.Col.TextSelectedBg] = CM.rgba(23,99,113)
    local config = imgui.ImFontConfig()
    config.MergeMode = false
    
    local font_path = getWorkingDirectory() .. '/resource/fonts/trebucbd.ttf'
    
    fnt_main = io.Fonts:AddFontFromFileTTF(font_path, 30.0, config, io.Fonts:GetGlyphRangesCyrillic())
    
    local icon_config = imgui.ImFontConfig()
    icon_config.MergeMode = true
    icon_config.GlyphOffset = imgui.ImVec2(0, 2)
    local fa_ranges = imgui.new.ImWchar[3](fa.min_range, fa.max_range, 0)
    
    fnt_icons = io.Fonts:AddFontFromMemoryCompressedBase85TTF(fa.get_font_data_base85('solid'), 28.0, icon_config, fa_ranges)
    
    local large_icon_config = imgui.ImFontConfig()
    fnt_icons_lg = io.Fonts:AddFontFromMemoryCompressedBase85TTF(fa.get_font_data_base85('solid'), 40.0, large_icon_config, fa_ranges)
end)

imgui.OnFrame(
    function() return menu_open[0] or menu_alpha > 0.001 or RunState.inventory_scan.active or RunState.buying_scan.active or RunState.selling.active or RunState.buying.active end,
    function(this)
        CM.scale=math.max(0.40, math.min(1.0, select(2,getScreenResolution())/1020))
        local touchIO=imgui.GetIO()
        if imgui.IsMouseDown(0) and math.abs(touchIO.MouseDelta.y)>0.5 then CM.lastMotion=CM.now() end
        CM.upload()
        local io = imgui.GetIO()
        local sw, sh = getScreenResolution()

        local ui_scale = math.min(1.0, (sh * 0.88) / 1020)
        if ui_scale < 0.55 then ui_scale = 0.55 end
        if ui_scale ~= last_ui_scale then
            imgui.GetStyle():ScaleAllSizes(ui_scale / last_ui_scale)
            last_ui_scale = ui_scale
        end
        local fscale = math.max(0.7, math.min(1.4, (tonumber(Prefs.font_pct) or 100) / 100))
        io.FontGlobalScale = ui_scale * fscale
        
        local win_w = sw * 0.98
        local win_h = sh * 0.90
        if win_w > 1200 then win_w = 1200 end

        if RunState.inventory_scan.active or RunState.buying_scan.active or RunState.selling.active or RunState.buying.active then
            local mod_w, mod_h = 460.0 * math.max(1.0, fscale), 280.0 * math.max(1.0, fscale)
            imgui.SetNextWindowPos(imgui.ImVec2(sw / 2, sh / 2), imgui.Cond.Always, imgui.ImVec2(0.5, 0.5))
            imgui.SetNextWindowSize(imgui.ImVec2(mod_w, mod_h), imgui.Cond.Always)
            
            imgui.PushStyleColor(imgui.Col.WindowBg, imgui.ImVec4(Palette.bg_secondary.x, Palette.bg_secondary.y, Palette.bg_secondary.z, 0.98))
            imgui.PushStyleColor(imgui.Col.Border, Palette.accent_primary)
            imgui.PushStyleVarFloat(imgui.StyleVar.WindowRounding, 20.0)
            imgui.PushStyleVarFloat(imgui.StyleVar.WindowBorderSize, 2.0)
            
            if imgui.Begin("##ScanningModal", nil, imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoMove) then
                local p = imgui.GetCursorScreenPos()
                local dl = imgui.GetWindowDrawList()
                
                local title = ""
                local subtitle = ""
                local icon = fa('spinner')
                local is_waiting = false
                local items_count = 0
                local accent_color = Palette.accent_primary

                if RunState.inventory_scan.active then
                    accent_color = Palette.accent_success
                    icon = fa('box_open')
                    items_count = #stock_items
                    if RunState.inventory_scan.stage == "waiting_user" then
                        title = u8"Ожидание инвентаря"
                        subtitle = u8"Пожалуйста, откройте свой инвентарь"
                        is_waiting = true
                    elseif RunState.inventory_scan.stage == "settings" then
                        title = u8"Настройка инвентаря"
                        subtitle = u8"Подготовка интерфейса CEF..."
                    elseif RunState.inventory_scan.stage == "parsing" then
                        title = u8"Чтение предметов"
                        subtitle=u8('Слоты: '..tostring(RunState.inventory_scan.seenCount or 0)..' / '..tostring(RunState.inventory_scan.expectedSlots or '?')..(RunState.inventory_scan.domComplete and ' / Количество считано' or ' / Читаю количество из CEF...'))
                    end
                elseif RunState.buying_scan.active then
                    icon = fa('shop')
                    items_count = #RunState.buying_scan.all_items
                    if RunState.buying_scan.stage == 'waiting_dialog' then
                        title = u8"Ожидание лавки"
                        subtitle = u8"Откройте диалоговое окно лавки"
                        is_waiting = true
                    elseif RunState.buying_scan.stage == 'waiting_category_menu' or RunState.buying_scan.stage == 'waiting_full_list_menu' then
                        title = u8"Навигация по меню"
                        subtitle = u8"Открываем полный список товаров..."
                    elseif RunState.buying_scan.stage == 'processing_page' then
                        title = u8"Сканирование товаров"
                        subtitle = u8"Считывание страницы: " .. RunState.buying_scan.current_page
                    elseif RunState.buying_scan.stage == 'closing' then
                        title = u8"Завершение"
                        subtitle = u8"Автоматическое закрытие диалогов..."
                    end
                elseif RunState.selling.active then
                    icon = fa('paper_plane')
                    items_count = RunState.selling.total
                    if RunState.selling.stage == 'waiting_dialog' then
                        title = u8"Ожидание лавки"
                        subtitle = u8"Откройте диалоговое окно лавки"
                        is_waiting = true
                    elseif RunState.selling.stage == 'waiting_cef' then
                        title = u8"Загрузка инвентаря"
                        subtitle = u8"Ожидание интерфейса лавки..."
                    elseif RunState.selling.stage == 'waiting_input' or RunState.selling.stage == 'next_item' then
                        title = u8"Выставление товаров"
                        local cur_name = RunState.selling.current_item and u8(RunState.selling.current_item.name) or u8"Товар"
                        subtitle = string.format(u8"Товар (%d из %d):\n%s", RunState.selling.current_idx, RunState.selling.total, cur_name)
                    elseif RunState.selling.stage == 'closing' then
                        title = u8"Завершение"
                        subtitle = u8"Закрываем окна..."
                    end
                elseif RunState.buying.active then
                    icon = fa('cart_arrow_down')
                    items_count = RunState.buying.total
                    if RunState.buying.stage == 'waiting_dialog' then
                        title = u8"Ожидание лавки"
                        subtitle = u8"Откройте диалоговое окно лавки"
                        is_waiting = true
                    elseif RunState.buying.stage == 'closing' then
                        title = u8"Завершение"
                        subtitle = u8"Закрываем окна..."
                    else
                        title = u8"Скупка товаров"
                        local cur_name = RunState.buying.current_item and u8(RunState.buying.current_item.name) or u8"Товар"
                        subtitle = string.format(u8"Товар (%d из %d):\n%s", RunState.buying.current_idx, RunState.buying.total, cur_name)
                    end
                end

                local bar_margin = 30.0
                local bar_h = 6.0
                local bar_y = p.y + 26.0
                local bar_w = mod_w - bar_margin * 2

                dl:AddRectFilled(imgui.ImVec2(p.x + bar_margin, bar_y), imgui.ImVec2(p.x + bar_margin + bar_w, bar_y + bar_h), imgui.ColorConvertFloat4ToU32(imgui.ImVec4(accent_color.x, accent_color.y, accent_color.z, 0.18)), bar_h/2)

                if is_waiting then
                    local pulse = (math.sin(CM.now() * 4) + 1) * 0.5
                    local seg_w = bar_w * 0.32
                    local seg_x = p.x + bar_margin + (bar_w - seg_w) * pulse
                    dl:AddRectFilled(imgui.ImVec2(seg_x, bar_y), imgui.ImVec2(seg_x + seg_w, bar_y + bar_h), imgui.ColorConvertFloat4ToU32(accent_color), bar_h/2)
                else
                    local t = (CM.now() * 0.6) % 1.0
                    local seg_w = bar_w * 0.4
                    local seg_x = p.x + bar_margin + (bar_w - seg_w) * t
                    dl:AddRectFilled(imgui.ImVec2(seg_x, bar_y), imgui.ImVec2(seg_x + seg_w, bar_y + bar_h), imgui.ColorConvertFloat4ToU32(accent_color), bar_h/2)
                end

                imgui.PushFont(fnt_main)

                local function drawCentered(text, y, col)
                    for line in text:gmatch("[^\r\n]+") do
                        local sz = imgui.CalcTextSize(line)
                        imgui.SetCursorScreenPos(imgui.ImVec2(p.x + (mod_w - sz.x)/2, y))
                        imgui.TextColored(col, line)
                        y = y + imgui.GetFontSize() + 6
                    end
                    return y
                end

                local title_y = drawCentered(title, bar_y + bar_h + 34, Palette.text_primary)
                local sub_y = drawCentered(subtitle, title_y + 6, Palette.text_secondary)
                
                if items_count > 0 then
                    local badge_txt = u8"Найдено товаров: " .. items_count
                    local bsz = imgui.CalcTextSize(badge_txt)
                    local bx = p.x + (mod_w - (bsz.x + 24))/2
                    local by = sub_y + 10
                    dl:AddRectFilled(imgui.ImVec2(bx, by), imgui.ImVec2(bx + bsz.x + 24, by + bsz.y + 12), imgui.ColorConvertFloat4ToU32(imgui.ImVec4(accent_color.x, accent_color.y, accent_color.z, 0.2)), 8.0)
                    dl:AddText(imgui.ImVec2(bx + 12, by + 6), imgui.ColorConvertFloat4ToU32(accent_color), badge_txt)
                end
                
                imgui.PopFont()

                local btn_h = 45.0
                local btn_w = mod_w - 40.0
                local btn_y = p.y + mod_h - btn_h - 20.0
                local btn_x = p.x + 20.0

                imgui.SetCursorScreenPos(imgui.ImVec2(btn_x, btn_y))
                if imgui.InvisibleButton("##cancel_scan", imgui.ImVec2(btn_w, btn_h)) then
                    if RunState.inventory_scan.active then RunState.inventory_scan.active = false end
                    if RunState.buying_scan.active then stopBuyingScan() end
                    if RunState.buying.active then RunState.buying.active = false end
                    menu_open[0] = true
                end

                local btn_active = imgui.IsItemActive()
                local c_bg = btn_active and imgui.ImVec4(Palette.accent_danger.x*0.8, Palette.accent_danger.y*0.8, Palette.accent_danger.z*0.8, 1) or Palette.bg_main
                
                dl:AddRectFilled(imgui.ImVec2(btn_x, btn_y), imgui.ImVec2(btn_x + btn_w, btn_y + btn_h), imgui.ColorConvertFloat4ToU32(c_bg), 12.0)
                dl:AddRect(imgui.ImVec2(btn_x, btn_y), imgui.ImVec2(btn_x + btn_w, btn_y + btn_h), imgui.ColorConvertFloat4ToU32(Palette.accent_danger), 12.0, 15, 1.5)

                imgui.PushFont(fnt_main)
                local c_txt = u8"Остоновить Сканирование"
                local csz = imgui.CalcTextSize(c_txt)
                dl:AddText(imgui.ImVec2(btn_x + (btn_w - csz.x)/2, btn_y + (btn_h - csz.y)/2), imgui.ColorConvertFloat4ToU32(Palette.accent_danger), c_txt)
                imgui.PopFont()
            end
            imgui.End()
            imgui.PopStyleVar(2)
            imgui.PopStyleColor(2)
            if not menu_open[0] then return end
        end

        imgui.PushStyleVarFloat(imgui.StyleVar.Alpha, menu_alpha)
        local fixed_w = sw * (tonumber(Prefs.win_w) or 92) / 100
        local fixed_h = sh * (tonumber(Prefs.win_h) or 88) / 100
        if CM_WinCenterX == nil then CM_WinCenterX, CM_WinCenterY = sw / 2, sh / 2 end
        imgui.SetNextWindowPos(imgui.ImVec2(CM_WinCenterX, CM_WinCenterY), imgui.Cond.Always, imgui.ImVec2(0.5, 0.5))
        imgui.SetNextWindowSize(imgui.ImVec2(fixed_w, fixed_h), imgui.Cond.Always)
        local flags = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoMove + imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoScrollbar

        imgui.PushStyleColor(imgui.Col.WindowBg, Palette.bg_main)
        imgui.PushStyleColor(imgui.Col.FrameBg, Palette.bg_tertiary)
        imgui.PushStyleColor(imgui.Col.Button, Palette.bg_tertiary)
        imgui.PushStyleColor(imgui.Col.ButtonHovered, CM.rgba(30,86,96))
        imgui.PushStyleColor(imgui.Col.ButtonActive, CM.rgba(28,112,124))
        imgui.PushStyleColor(imgui.Col.ChildBg, Palette.bg_main)
        imgui.PushStyleColor(imgui.Col.Text, Palette.text_primary)

        if imgui.Begin("CentralMarketMobile", menu_open, flags) then
            imgui.PushFont(fnt_main)

            local window_width = imgui.GetWindowWidth()

            imgui.SetCursorPos(imgui.ImVec2(0, 0))
            imgui.InvisibleButton("##cm_drag_handle", imgui.ImVec2(window_width - 62, 60))
            if imgui.IsItemActive() and imgui.IsMouseDragging(0) then
                local mdelta = imgui.GetIO().MouseDelta
                CM_WinCenterX = CM_WinCenterX + mdelta.x
                CM_WinCenterY = CM_WinCenterY + mdelta.y
            end

            imgui.SetCursorPosX(window_width - 62)
            imgui.SetCursorPosY(8)
            if imgui.Button("X##close_main", imgui.ImVec2(52, 52)) then
                menu_open[0] = false
            end

            imgui.SetCursorPos(imgui.ImVec2(CM.k(24), CM.k(10)))
            imgui.TextColored(Palette.accent_primary, "Central Market")
            imgui.SetCursorPos(imgui.ImVec2(CM.k(24), CM.k(48)))
            imgui.TextColored(Palette.accent_danger, "By")
            imgui.SameLine(nil, 5)
            imgui.TextColored(Palette.accent_primary, "Edward")
            imgui.SetCursorPos(imgui.ImVec2(CM.k(20), CM.k(95)))
            local tab_btn_w = (window_width - CM.k(80)) / 5
            for _, tab in ipairs({{1, fa('tag')..'  '..u8"Продажа"}, {2, fa('cart_shopping')..'  '..u8"Скупка"}, {5, fa('clock_rotate_left')..'  '..u8"Сделки"}, {4, fa('file_lines')..'  '..u8"Конфиги"}, {3, fa('gear')..'  '..u8"Настройки"}}) do
                if tab[1] ~= 1 then imgui.SameLine() end
                local active = current_tab == tab[1]
                if active then imgui.PushStyleColor(imgui.Col.Button, Palette.accent_primary);imgui.PushStyleColor(imgui.Col.Text, Palette.bg_main) end
                if imgui.Button(tab[2], imgui.ImVec2(tab_btn_w, CM.touch(66))) then
                    if tab[1] == 4 then CM.profileKind=(CM.lastTradeTab or 1)==1 and'sell'or'buy';selected_buy_profile=nil;buy_config_modal_open[0] = true else current_tab = tab[1];if current_tab==1 or current_tab==2 then CM.lastTradeTab=current_tab end end
                end
                if active then imgui.PopStyleColor(2) end
            end
            imgui.Spacing()

            if current_tab == 1 or current_tab == 2 then
                CM.trade(current_tab == 1, window_width)

            elseif current_tab == 5 then
                CM.drawHistory(window_width)
            elseif current_tab == 3 then
                local settings_child_h = imgui.GetContentRegionAvail().y - 60
                if settings_child_h < 100 then settings_child_h = 100 end
                imgui.BeginChild("##SettingsScroll", imgui.ImVec2(0, settings_child_h), false)

                local settings_wheel = imgui.GetIO().MouseWheel
                if settings_wheel ~= 0 and imgui.IsWindowHovered() then imgui.SetScrollY(imgui.GetScrollY() - settings_wheel * 45) end
                local mp_s = imgui.GetIO().MousePos
                if imgui.IsMouseDown(0) and (imgui.IsWindowHovered() or drag_scroll.settings_down) then
                    if drag_scroll.settings_down then
                        imgui.SetScrollY(imgui.GetScrollY() - (mp_s.y - drag_scroll.settings_y))
                    end
                    drag_scroll.settings_down = true
                    drag_scroll.settings_y = mp_s.y
                else
                    drag_scroll.settings_down = false
                end

                imgui.PushStyleVarVec2(imgui.StyleVar.FramePadding, imgui.ImVec2(10.0, 10.0))
                imgui.PushStyleVarVec2(imgui.StyleVar.ItemSpacing, imgui.ImVec2(10.0, 15.0))
                imgui.Spacing()

                CM.priceSettings()
                imgui.TextColored(Palette.accent_primary,u8"Инвентарь и копирование")
                local hideInventory=imgui.new.bool(Prefs.hide_inventory)
                if imgui.Checkbox(u8"Скрывать инвентарь при сканировании и выставлении",hideInventory)then Prefs.hide_inventory=hideInventory[0];writeJsonToDisk(FILE_SETTINGS,Prefs)end
                if imgui.Button(u8(CM.copy.armed and"Отменить копирование лавки"or"Скопировать следующую лавку"),imgui.ImVec2(650,CM.touch(76)))then
                    if CM.copy.armed then CM.copy.armed=false;CM.copy.stage='idle'else CM.armCopy()end
                end
                imgui.TextWrapped(u8"Включите копирование, откройте нужную лавку. Затем выберите продажу или скупку и задайте название конфига.")
                imgui.Separator()
                imgui.TextColored(Palette.accent_primary, u8"Автоматизация имени")
                if imgui.Checkbox(u8"Авто-выставление названия лавки##fbautoname", b_auto_name) then
                    Prefs.auto_name = b_auto_name[0]
                    writeJsonToDisk(FILE_SETTINGS, Prefs)
                end
                imgui.Spacing()

                imgui.TextColored(Palette.text_secondary, u8"Название вашей лавки:")
                imgui.PushItemWidth(520)
                if imgui.InputText("##shopnamefb", buf_shop_name, 64) then
                    Prefs.shop_name = ffi.string(buf_shop_name)
                    writeJsonToDisk(FILE_SETTINGS, Prefs)
                end
                imgui.PopItemWidth()

                imgui.Dummy(imgui.ImVec2(0, 10))
                imgui.Separator()
                imgui.Spacing()

                imgui.TextColored(Palette.accent_primary, u8"Размер окна и шрифт")
                imgui.Spacing()
                imgui.TextColored(Palette.text_secondary, u8"Применяется после отпускания ползунка")
                imgui.Spacing()

                SZ.slider(u8"Ширина окна", "##winwfb", SZ.w, 50, 100, u8"%d %%", "win_w")
                SZ.slider(u8"Высота окна", "##winhfb", SZ.h, 50, 100, u8"%d %%", "win_h")
                SZ.slider(u8"Размер шрифта", "##fontfb", SZ.f, 70, 140, u8"%d %%", "font_pct")

                if imgui.Button(u8"Сбросить размеры и шрифт", imgui.ImVec2(520, 52)) then
                    Prefs.win_w, Prefs.win_h, Prefs.font_pct = 92, 88, 100
                    SZ.w[0], SZ.h[0], SZ.f[0] = 92, 88, 100
                    writeJsonToDisk(FILE_SETTINGS, Prefs)
                end

                imgui.Dummy(imgui.ImVec2(0, 10))
                imgui.Separator()
                imgui.Spacing()

                imgui.TextColored(Palette.accent_primary, u8"Задержки / Скорость")
                imgui.Spacing()

                imgui.TextColored(Palette.text_secondary, u8"КД между диалогами (скупка): чем меньше, тем быстрее")
                imgui.PushItemWidth(520)
                imgui.SliderInt("##dialogdelayfb", i_dialog_delay, 0, 2000, u8"%d мс")
                imgui.PopItemWidth()
                if i_dialog_delay[0] < 0 then i_dialog_delay[0] = 0 end
                imgui.Spacing()

                imgui.TextColored(Palette.text_secondary, u8"Задержка выставления через CEF (продажа): чем ниже, тем быстрее")
                imgui.PushItemWidth(520)
                imgui.SliderInt("##cefdelayfb", i_cef_delay, 200, 5000, u8"%d мс")
                imgui.PopItemWidth()
                if i_cef_delay[0] < 100 then i_cef_delay[0] = 100 end

                imgui.PopStyleVar(2)

                imgui.Dummy(imgui.ImVec2(0, 10))
                imgui.Separator()
                imgui.Spacing()

                imgui.TextColored(Palette.accent_primary, u8"Плавающая кнопка Central Market")
                imgui.Spacing()

                if imgui.Checkbox(u8"Показывать кнопку на экране##fbshowfloat", b_show_float_button) then
                    Prefs.show_float_button = b_show_float_button[0]
                    writeJsonToDisk(FILE_SETTINGS, Prefs)
                end

                if imgui.Checkbox(u8"Показывать кнопку даже при открытом меню##fbalwaysvis", b_float_always_visible) then
                    Prefs.float_btn_always_visible = b_float_always_visible[0]
                    writeJsonToDisk(FILE_SETTINGS, Prefs)
                end

                imgui.Spacing()
                if imgui.Checkbox(u8"Режим перемещения кнопки (потяните кнопку)##fbmovemode", b_float_btn_move_mode) then
                    if not b_float_btn_move_mode[0] then
                        writeJsonToDisk(FILE_SETTINGS, Prefs)
                        sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Позиция кнопки сохранена!", -1)
                    end
                end

                imgui.Spacing()
                local settings_btn_w = (imgui.GetContentRegionAvail().x - 10) / 2
                if imgui.Button(u8"Сбросить позицию кнопки", imgui.ImVec2(settings_btn_w, 52)) then
                    Prefs.float_btn_x = FLOAT_BTN_DEFAULT_X
                    Prefs.float_btn_y = FLOAT_BTN_DEFAULT_Y
                    writeJsonToDisk(FILE_SETTINGS, Prefs)
                end
                imgui.SameLine()
                imgui.Dummy(imgui.ImVec2(10, 0))
                imgui.SameLine()
                if imgui.Button(u8"Сохранить настройки", imgui.ImVec2(settings_btn_w, 52)) then
                    Prefs.auto_name = b_auto_name[0]
                    Prefs.shop_name = ffi.string(buf_shop_name)
                    Prefs.dialog_delay = i_dialog_delay[0]
                    Prefs.cef_delay = i_cef_delay[0]
                    Prefs.show_float_button = b_show_float_button[0]
                    Prefs.float_btn_always_visible = b_float_always_visible[0]
                    writeJsonToDisk(FILE_SETTINGS, Prefs)
                    sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Настройки успешно сохранены!", -1)
                end

                imgui.Dummy(imgui.ImVec2(0, 15))
                imgui.EndChild()

            end

            imgui.PopFont()
        end
        imgui.End()
        imgui.PopStyleColor(7)
        imgui.PopStyleVar()

        if buy_config_modal_open[0] and menu_open[0] then
            local profileTarget=CM.profileKind=='sell'and sell_cfg or buy_cfg
            local profiles=CM.profileKind=='sell'and CM.sellProfiles or buy_profiles
            local profilesPath=CM.profileKind=='sell'and(ROOT_DIR..'cm_sell_profiles.json')or FILE_BUY_PROFILES
            local modal_w = math.min(sw * 0.55, 700)
            local modal_h = math.min(sh * 0.75, 680)
            if CM_ConfigCenterX == nil then CM_ConfigCenterX, CM_ConfigCenterY = sw / 2, sh / 2 end
            imgui.SetNextWindowPos(imgui.ImVec2(CM_ConfigCenterX, CM_ConfigCenterY), imgui.Cond.Always, imgui.ImVec2(0.5, 0.5))
            imgui.SetNextWindowSize(imgui.ImVec2(modal_w, modal_h), imgui.Cond.Always)
            imgui.SetNextWindowFocus()
            imgui.PushStyleColor(imgui.Col.WindowBg, Palette.bg_main)
            imgui.PushStyleColor(imgui.Col.Text, Palette.text_primary)
            imgui.PushStyleColor(imgui.Col.Border, Palette.accent_primary)
            imgui.PushStyleVarFloat(imgui.StyleVar.WindowBorderSize, 1.5)
            local modal_flags = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoScrollbar
            if imgui.Begin(u8"Конфиги скупки", buy_config_modal_open, modal_flags) then
                local modal_win_w = imgui.GetWindowWidth()

                imgui.SetCursorPos(imgui.ImVec2(0, 0))
                imgui.InvisibleButton("##cfg_drag_handle", imgui.ImVec2(modal_win_w - 54, 46))
                if imgui.IsItemActive() and imgui.IsMouseDragging(0) then
                    local mdelta = imgui.GetIO().MouseDelta
                    CM_ConfigCenterX = CM_ConfigCenterX + mdelta.x
                    CM_ConfigCenterY = CM_ConfigCenterY + mdelta.y
                end

                imgui.SetCursorPosX(modal_win_w - 50)
                imgui.SetCursorPosY(6)
                if imgui.Button("X##close_buyconfigs", imgui.ImVec2(40, 40)) then
                    buy_config_modal_open[0] = false
                    ffi.fill(buy_profile_name_buf, ffi.sizeof(buy_profile_name_buf))
                end
                local modal_title = u8(CM.profileKind=='sell'and'Конфиги продажи'or'Конфиги скупки')
                local modal_title_w = imgui.CalcTextSize(modal_title).x
                imgui.SetCursorPosX((modal_win_w - modal_title_w) / 2)
                imgui.SetCursorPosY(10)
                imgui.TextColored(Palette.accent_primary, modal_title)
                imgui.Dummy(imgui.ImVec2(0, 10))
                imgui.Separator()
                imgui.Spacing()

                imgui.TextColored(Palette.accent_primary, u8"Сохранить текущий список как:")
                imgui.PushItemWidth(-140)
                imgui.InputTextWithHint("##newprofilename", u8"Название нового профиля...", buy_profile_name_buf, 64)
                imgui.PopItemWidth()
                imgui.SameLine()
                if imgui.Button(u8"Сохранить", imgui.ImVec2(120, 40)) then
                    local pname = ffi.string(buy_profile_name_buf)
                    if pname ~= "" then
                        local ok, copy = pcall(cjson.decode, cjson.encode(profileTarget))
                        if ok then
                            profiles[pname] = copy
                            writeJsonToDisk(profilesPath, profiles)
                            selected_buy_profile = pname
                            sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Профиль сохранён: " .. u8:decode(pname), -1)
                        end
                    end
                end

                imgui.Spacing()
                imgui.Separator()
                imgui.Spacing()
                imgui.TextColored(Palette.accent_primary, u8"Сохранённые профили:")
                imgui.Spacing()

                local profile_names = {}
                for name in pairs(profiles) do table.insert(profile_names, name) end
                table.sort(profile_names)

                imgui.BeginChild("##BuyProfilesList", imgui.ImVec2(-1, -60), true)
                if #profile_names == 0 then
                    imgui.TextColored(Palette.text_secondary, u8"Пока нет сохранённых профилей")
                end
                for _, pname in ipairs(profile_names) do
                    local is_sel = (pname == selected_buy_profile)
                    if is_sel then imgui.PushStyleColor(imgui.Col.Header, Palette.accent_primary) end
                    if imgui.Selectable(pname .. "##profsel", is_sel, nil, imgui.ImVec2(0, 34)) then
                        selected_buy_profile = pname
                    end
                    if is_sel then imgui.PopStyleColor() end
                end
                imgui.EndChild()

                imgui.Spacing()

                local modal_btn_w = (imgui.GetContentRegionAvail().x - 10) / 2
                if imgui.Button(u8"Загрузить##loadprofile", imgui.ImVec2(modal_btn_w, 44)) then
                    if selected_buy_profile and profiles[selected_buy_profile] then
                        local ok, copy = pcall(cjson.decode, cjson.encode(profiles[selected_buy_profile]))
                        if ok and type(copy) == "table" then
                            for k in pairs(profileTarget) do profileTarget[k] = nil end
                            for i, v in ipairs(copy) do profileTarget[i] = v end
                            writeJsonToDisk(CM.profileKind=='sell'and FILE_CFG_SELL or FILE_CFG_BUY, profileTarget)
                            qty_bufs_buy = {};qty_bufs_sell={}
                            cost_bufs_buy = {};cost_bufs_sell={}
                            sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Профиль загружен: " .. u8:decode(selected_buy_profile), -1)
                        end
                    end
                end
                imgui.SameLine()
                if imgui.Button(u8"Удалить##delprofile", imgui.ImVec2(modal_btn_w, 44)) then
                    if selected_buy_profile then
                        profiles[selected_buy_profile] = nil
                        writeJsonToDisk(profilesPath, profiles)
                        selected_buy_profile = nil
                    end
                end
            end
            imgui.End()
            imgui.PopStyleVar()
            imgui.PopStyleColor(3)
        end
    end
)

imgui.OnFrame(function()return menu_open[0]and(CM.copy.stage=='choose'or CM.copy.stage=='name')end,function()CM.copyDialog()end)

function ToggleMenu()
    menu_open[0] = not menu_open[0]
    if menu_open[0] then
        if CM.inventory and not CM.inventory.scanning and not CM.inventory.saleOnly and CM.inventory.count>0 then stock_items=CM.inventoryRows();list_cache_sell.query=nil end
        sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Меню открыто!", -1)
    end
end

imgui.OnFrame(
    function()
        return Prefs.show_float_button and (not menu_open[0] or Prefs.float_btn_always_visible) and not RunState.inventory_scan.active and not RunState.buying_scan.active and not RunState.selling.active and not RunState.buying.active
    end,
    function(this)
        local sw, sh = getScreenResolution()

        local pos_x = Prefs.float_btn_x * sw
        local pos_y = Prefs.float_btn_y * sh

        imgui.SetNextWindowPos(imgui.ImVec2(pos_x, pos_y), imgui.Cond.Always)
        imgui.SetNextWindowSize(imgui.ImVec2(FLOAT_BTN_W, FLOAT_BTN_H), imgui.Cond.Always)

        local flags = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoScrollbar +
                      imgui.WindowFlags.NoBackground + imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoMove +
                      imgui.WindowFlags.NoFocusOnAppearing + imgui.WindowFlags.NoNav

        imgui.PushStyleVarFloat(imgui.StyleVar.WindowBorderSize, 0.0)
        imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, imgui.ImVec2(0, 0))

        if imgui.Begin("##CMFloatButton", nil, flags) then
            local p = imgui.GetCursorScreenPos()
            local dl = imgui.GetWindowDrawList()

            local gold_top       = imgui.ImVec4(1.00, 0.87, 0.35, 1.00)
            local gold_bottom    = imgui.ImVec4(0.85, 0.62, 0.02, 1.00)
            local gold_top_hov   = imgui.ImVec4(1.00, 0.92, 0.50, 1.00)
            local gold_bottom_hov= imgui.ImVec4(0.95, 0.70, 0.05, 1.00)
            local gold_top_act   = imgui.ImVec4(0.80, 0.60, 0.05, 1.00)
            local gold_bottom_act= imgui.ImVec4(0.65, 0.47, 0.00, 1.00)
            local border_dark    = imgui.ImVec4(0.45, 0.30, 0.00, 1.00)
            local shine          = imgui.ImVec4(1.00, 1.00, 1.00, 0.35)
            local text_outline   = imgui.ImVec4(0.30, 0.16, 0.00, 1.00)

            imgui.InvisibleButton("##cm_float_btn", imgui.ImVec2(FLOAT_BTN_W, FLOAT_BTN_H))
            local hovered = imgui.IsItemHovered()
            local active = imgui.IsItemActive()

            if b_float_btn_move_mode[0] and active then
                local delta = imgui.GetIO().MouseDelta
                if delta.x ~= 0 or delta.y ~= 0 then
                    Prefs.float_btn_x = Prefs.float_btn_x + (delta.x / sw)
                    Prefs.float_btn_y = Prefs.float_btn_y + (delta.y / sh)

                    local max_x = 1.0 - (FLOAT_BTN_W / sw)
                    local max_y = 1.0 - (FLOAT_BTN_H / sh)
                    if Prefs.float_btn_x < 0 then Prefs.float_btn_x = 0 end
                    if Prefs.float_btn_y < 0 then Prefs.float_btn_y = 0 end
                    if Prefs.float_btn_x > max_x then Prefs.float_btn_x = max_x end
                    if Prefs.float_btn_y > max_y then Prefs.float_btn_y = max_y end
                end
            elseif not b_float_btn_move_mode[0] and hovered and imgui.IsMouseReleased(0) then
                ToggleMenu()
            end

            local fill_col
            if active then
                fill_col = gold_bottom_act
            elseif hovered then
                fill_col = gold_top_hov
            else
                fill_col = gold_top
            end

            local rounding = 18.0
            local p_max = imgui.ImVec2(p.x + FLOAT_BTN_W, p.y + FLOAT_BTN_H)

            dl:AddRectFilled(imgui.ImVec2(p.x + 2, p.y + 5), imgui.ImVec2(p_max.x + 2, p_max.y + 6), imgui.ColorConvertFloat4ToU32(imgui.ImVec4(0,0,0,0.40)), rounding)

            dl:AddRectFilled(p, p_max, imgui.ColorConvertFloat4ToU32(fill_col), rounding)

            dl:AddRectFilled(imgui.ImVec2(p.x + 3, p.y + FLOAT_BTN_H * 0.55), imgui.ImVec2(p_max.x - 3, p_max.y - 3), imgui.ColorConvertFloat4ToU32(imgui.ImVec4(0,0,0,0.12)), rounding * 0.5)

            dl:AddRect(p, p_max, imgui.ColorConvertFloat4ToU32(border_dark), rounding, 15, 2.0)

            dl:AddRectFilled(imgui.ImVec2(p.x + 10, p.y + 4), imgui.ImVec2(p_max.x - 10, p.y + FLOAT_BTN_H * 0.32), imgui.ColorConvertFloat4ToU32(shine), 10.0)

            local function drawOutlinedText(font, text, x, y, col)
                imgui.PushFont(font)
                local ocol = imgui.ColorConvertFloat4ToU32(text_outline)
                dl:AddText(imgui.ImVec2(x - 1, y - 1), ocol, text)
                dl:AddText(imgui.ImVec2(x + 1, y - 1), ocol, text)
                dl:AddText(imgui.ImVec2(x - 1, y + 1), ocol, text)
                dl:AddText(imgui.ImVec2(x + 1, y + 1), ocol, text)
                dl:AddText(imgui.ImVec2(x, y), col, text)
                imgui.PopFont()
            end

            local icon = fa('shop')
            imgui.PushFont(fnt_icons)
            local isz = imgui.CalcTextSize(icon)
            imgui.PopFont()

            imgui.PushFont(fnt_main)
            local label = u8"Central Market"
            local tsz = imgui.CalcTextSize(label)
            imgui.PopFont()

            local gap = 10.0
            local total_w = isz.x + gap + tsz.x
            local start_x = p.x + (FLOAT_BTN_W - total_w) / 2
            local center_y = p.y + FLOAT_BTN_H / 2

            drawOutlinedText(fnt_icons, icon, start_x, center_y - isz.y / 2, 0xFFFFFFFF)
            drawOutlinedText(fnt_main, label, start_x + isz.x + gap, center_y - tsz.y / 2, 0xFFFFFFFF)

            if b_float_btn_move_mode[0] then
                imgui.PushFont(fnt_main)
                local hint = u8"Перетащите кнопку"
                local hsz = imgui.CalcTextSize(hint)
                dl:AddRectFilled(imgui.ImVec2(p.x, p.y - hsz.y - 10), imgui.ImVec2(p.x + hsz.x + 16, p.y - 4), imgui.ColorConvertFloat4ToU32(imgui.ImVec4(0,0,0,0.75)), 6.0)
                dl:AddText(imgui.ImVec2(p.x + 8, p.y - hsz.y - 7), imgui.ColorConvertFloat4ToU32(gold_top), hint)
                imgui.PopFont()
            end
        end
        imgui.End()
        imgui.PopStyleVar(2)
    end
)

function main()
    CM.initialize()
    lua_thread.create(function()CM.loadHistory()end)
    while not isSampAvailable() do wait(100) end
    
    lua_thread.create(function()
        local wait_start = 0
        while true do
            wait(RunState.selling.active and 25 or 100)
            if RunState.selling.active then
                if RunState.selling.stage == 'waiting_cef_data' then
                    if wait_start == 0 then wait_start = CM.now() end
                    
                    local now = CM.now()
                    local inv=CM.inventory
                    if RunState.selling.last_packet_time > 0 and inv and PK.invOpen
                       and ((inv.maxSlots and inv.count>=inv.maxSlots)
                         or (not inv.maxSlots and now-RunState.selling.last_packet_time>0.5)) then
                        RunState.selling.stage = 'running'
                        wait_start = 0
                        local running=RunState.selling
                        local ok,why=pcall(processSellingCoroutine)
                        if not ok then CM.fail(running,'Ошибка выставления: '..tostring(why))end
                    elseif now - wait_start > 45.0 then
                        sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Ошибка: Данные лавки не поступили (таймаут).", -1)
                        RunState.selling.active = false
                        wait_start = 0
                    end
                else
                    wait_start = 0
                end
            else
                wait_start = 0
            end
        end
    end)

    sampRegisterChatCommand('centralmarket', ToggleMenu)
    sampRegisterChatCommand('cm', ToggleMenu)

    sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}загружен, {c0c0c0}/cm{FFFFFF} - открыть меню {FF0000}By {00FFFF}Edward", -1)

    while true do
        wait(0)
        CM.flushHistory()
        CM.historyIndexStep()
        CM.pollDOM()
        CM.stepHide()
        CM.stepCopy()
        CM.watchdog()
        if menu_open[0] ~= prev_menu_open then
            prev_menu_open = menu_open[0]
            animateMenuFade(menu_open[0])
        end
    end
end
function DrawAccentButton(id, label, w, h, col, icon, dl)
    local p = imgui.GetCursorScreenPos()
    local clicked = false
    if imgui.InvisibleButton(id, imgui.ImVec2(w, h)) then clicked = true end
    local active = imgui.IsItemActive()
    local bg = active and imgui.ImVec4(col.x*0.8, col.y*0.8, col.z*0.8, 1) or col
    dl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + h), imgui.ColorConvertFloat4ToU32(bg), 12.0)
    
    local c_w = 0
    imgui.PushFont(fnt_icons)
    local i_sz = icon and imgui.CalcTextSize(icon) or imgui.ImVec2(0,0)
    imgui.PopFont()
    imgui.PushFont(fnt_main)
    local t_sz = imgui.CalcTextSize(label)
    imgui.PopFont()
    
    if icon then c_w = i_sz.x + 10 + t_sz.x else c_w = t_sz.x end
    local start_x = p.x + (w - c_w) / 2
    
    if icon then
        imgui.PushFont(fnt_icons)
        dl:AddText(imgui.ImVec2(start_x, p.y + (h - i_sz.y)/2), 0xFFFFFFFF, icon)
        imgui.PopFont()
        start_x = start_x + i_sz.x + 10
    end
    imgui.PushFont(fnt_main)
    dl:AddText(imgui.ImVec2(start_x, p.y + (h - t_sz.y)/2), 0xFFFFFFFF, label)
    imgui.PopFont()
    
    return clicked
end

function renderTargetCard(item, is_sell, index, target_table)
    local w = imgui.GetContentRegionAvail().x
    local h = 80.0 
    local p = imgui.GetCursorScreenPos()
    local dl = imgui.GetWindowDrawList()

    imgui.SetCursorScreenPos(p)
    imgui.InvisibleButton("##tgt_"..tostring(is_sell).."_"..index, imgui.ImVec2(w, h))
    local is_active = imgui.IsItemActive()

    if imgui.IsItemHovered() and imgui.IsMouseReleased(0) and not swipe_state.is_dragging then
        edit_modal.active = true
        edit_modal.item = item
        edit_modal.index = index
        edit_modal.is_sell = is_sell
        edit_modal.target_table = target_table
        ffi.copy(edit_modal.buf_price, tostring(item.price))
        ffi.copy(edit_modal.buf_amount, tostring(item.amount or 1))
    end

    local bg_col = is_active and Palette.bg_tertiary or Palette.bg_secondary
    dl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + h), imgui.ColorConvertFloat4ToU32(bg_col), 12.0)
    
    local accent = is_sell and Palette.accent_success or Palette.accent_primary
    dl:AddRectFilled(p, imgui.ImVec2(p.x + 6, p.y + h), imgui.ColorConvertFloat4ToU32(accent), 12.0, 1 + 8)

    imgui.PushFont(fnt_icons)
    local gear_icon = fa('gear')
    local gsz = imgui.CalcTextSize(gear_icon)
    local gear_x = p.x + w - gsz.x - 15.0
    dl:AddText(imgui.ImVec2(gear_x, p.y + (h - gsz.y)/2), imgui.ColorConvertFloat4ToU32(Palette.text_secondary), gear_icon)
    imgui.PopFont()

    local text_x = p.x + 20.0
    imgui.PushFont(fnt_main)
    local name_str = u8(item.name)
    
    dl:PushClipRect(imgui.ImVec2(text_x, p.y), imgui.ImVec2(gear_x - 10, p.y + h), true)
    dl:AddText(imgui.ImVec2(text_x, p.y + 12), imgui.ColorConvertFloat4ToU32(Palette.text_primary), name_str)
    dl:PopClipRect()

    local price_str = formatCash(item.price) .. " $  •  " .. (item.amount or 1) .. " шт."
    dl:AddText(imgui.ImVec2(text_x, p.y + 40), imgui.ColorConvertFloat4ToU32(accent), price_str)
    imgui.PopFont()

    imgui.Dummy(imgui.ImVec2(0, 8))
end

function renderSourceCard(item, is_sell, index, target_table)
    local w = imgui.GetContentRegionAvail().x
    local h = 65.0 
    local p = imgui.GetCursorScreenPos()
    local dl = imgui.GetWindowDrawList()

    local is_added = false
    if is_sell then
        for _, v in ipairs(target_table) do
            if v.name == item.name then is_added = true break end
        end
    end

    imgui.SetCursorScreenPos(p)
    imgui.InvisibleButton("##src_"..tostring(is_sell).."_"..index, imgui.ImVec2(w, h))
    local is_active = imgui.IsItemActive()

    if imgui.IsItemHovered() and imgui.IsMouseReleased(0) and not swipe_state.is_dragging then
        if not is_added then
            table.insert(target_table, {
                name = item.name,
                model_id = item.model_id or item.index,
                amount = item.max_amount or 1, 
                max_amount = item.max_amount,
                price = 1000,
                use_max = false
            })
            if is_sell then writeJsonToDisk(FILE_CFG_SELL, sell_cfg) else writeJsonToDisk(FILE_CFG_BUY, buy_cfg) end
        end
    end

    local bg_col = Palette.bg_main
    local border_col = Palette.border
    if is_added then
        bg_col = imgui.ImVec4(Palette.accent_success.x, Palette.accent_success.y, Palette.accent_success.z, 0.15)
        border_col = imgui.ImVec4(Palette.accent_success.x, Palette.accent_success.y, Palette.accent_success.z, 0.4)
    elseif is_active then
        bg_col = Palette.bg_tertiary
    end

    dl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + h), imgui.ColorConvertFloat4ToU32(bg_col), 10.0)
    dl:AddRect(p, imgui.ImVec2(p.x + w, p.y + h), imgui.ColorConvertFloat4ToU32(border_col), 10.0, 15, 1.5)

    local icon_sz = 40.0
    local icon_x = p.x + 12.0
    local icon_y = p.y + (h - icon_sz) / 2
    local icon_bg = is_added and Palette.accent_success or Palette.bg_tertiary
    local icon_text_col = is_added and Palette.bg_main or Palette.text_secondary
    dl:AddCircleFilled(imgui.ImVec2(icon_x + icon_sz/2, icon_y + icon_sz/2), icon_sz/2, imgui.ColorConvertFloat4ToU32(icon_bg))
    
    imgui.PushFont(fnt_icons)
    local item_icon = is_added and fa('check') or (is_sell and fa('box') or fa('tag'))
    local isz = imgui.CalcTextSize(item_icon)
    dl:AddText(imgui.ImVec2(icon_x + (icon_sz - isz.x)/2, icon_y + (icon_sz - isz.y)/2), imgui.ColorConvertFloat4ToU32(icon_text_col), item_icon)
    imgui.PopFont()

    imgui.PushFont(fnt_icons)
    local plus_icon = is_added and fa('check') or fa('plus')
    local psz = imgui.CalcTextSize(plus_icon)
    local p_col = is_added and Palette.accent_success or (is_active and Palette.accent_success or Palette.text_secondary)
    local plus_x = p.x + w - psz.x - 15.0
    dl:AddText(imgui.ImVec2(plus_x, p.y + (h - psz.y)/2), imgui.ColorConvertFloat4ToU32(p_col), plus_icon)
    imgui.PopFont()

    local text_x = icon_x + icon_sz + 12.0
    imgui.PushFont(fnt_main)
    local name_str = u8(item.name)
    local text_y = p.y + (h - imgui.GetFontSize()) / 2
    
    dl:PushClipRect(imgui.ImVec2(text_x, p.y), imgui.ImVec2(plus_x - 10, p.y + h), true)
    
    if item.amount then
        dl:AddText(imgui.ImVec2(text_x, p.y + 10), imgui.ColorConvertFloat4ToU32(is_added and Palette.text_secondary or Palette.text_primary), name_str)
        dl:AddText(imgui.ImVec2(text_x, p.y + 36), imgui.ColorConvertFloat4ToU32(Palette.text_secondary), u8"В наличии: " .. item.amount)
    else
        dl:AddText(imgui.ImVec2(text_x, text_y), imgui.ColorConvertFloat4ToU32(Palette.text_primary), name_str)
    end
    
    dl:PopClipRect()
    imgui.PopFont()

    imgui.Dummy(imgui.ImVec2(0, 8))
end

function toLowerRu(str)
    if type(str) ~= "string" then return "" end
    return (str:gsub(".", CYRILLIC_LOWER_MAP))
end

function formatCash(amount)
    return CM.money(amount)
end

function CM.readSaleSlots(st)
    local inv=CM.inventory
    st.expectedSlots=inv.maxSlots
    local need=false
    local wanted={}
    for _,cfg in ipairs(st.config or {})do
        local id=tonumber(cfg.model_id or cfg.index)
        if id then wanted[id]=true else need=true end
        if cfg.plate or variantValue('enchant',cfg.enchant) or variantValue('quality',cfg.quality) then need=true end
    end
    for _,raw in pairs(inv.slots)do
        if wanted[tonumber(raw.item)] and tonumber(raw.available)~=0 then
            local kind=labelKind(raw.item,raw.accessory)
            if kind~='S' or not raw.amount then need=true;break end
        end
    end
    if need and CM.beginDOM(st) then
        local reader=CM.dom
        while st.active and CM.dom==reader and not reader.payload and not reader.error and CM.now()-reader.started<1.6 do wait(20) end
        if CM.dom==reader then
            if st.active and reader.payload and not reader.error then
                local bytes=reader.payload:gsub('..',function(h)return string.char(tonumber(h,16))end)
                local ok,result=pcall(cjson.decode,bytes)
                if ok then CM.applyDOM(result,st) end
            end
            print('[Central Market] sale reader='..tostring(st.domComplete)..' time='..(CM.now()-reader.started))
            CM.stopDOM()
        end
    end
    if st.active and RunState.selling==st then
        if need and not st.domComplete then
            for _,raw in pairs(inv.slots)do
                if wanted[tonumber(raw.item)] and labelKind(raw.item,raw.accessory)~='S' and not CM.blocked(CM.row(raw,''),true) then
                    CM.fail(st,'Не удалось проверить характеристики товара. Повторите выставление.')
                    return
                end
            end
        end
        st.available_items=CM.inventoryRows()
    end
end

function processSellingCoroutine()
    local selling=RunState.selling
    local function isCurrentSale()return selling.active and RunState.selling==selling end
    CM.readSaleSlots(selling)
    if not isCurrentSale()then return end
    local skipped=0
    local missing={}
    sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Предметов в инвентаре: " .. #selling.available_items .. ". Ищем совпадения...", -1)
    local nextClickAt=0
    
    local items_exhibited = 0
    local mismatch=0
    local plan=CM.salePlan(selling.config or sell_cfg,selling.available_items)
    for i,job in ipairs(plan)do
        local config_item=job.cfg
        if not isCurrentSale() then 
            sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Выставление принудительно остановлено!", -1)
            break 
        end
        
        local display_name = config_item.name and tostring(config_item.name) or "Неизвестный товар"
        
        local target_model_id,matched_slots=job.id,job.rows
        if job.mismatch then mismatch=mismatch+1 end
        if #matched_slots > 0 then
            for _, match in ipairs(matched_slots) do
                if not isCurrentSale() then break end
                
                while isCurrentSale() and CM.now()<nextClickAt do wait(20) end
                if not isCurrentSale() then return end
                local raw=CM.inventory and CM.inventory.slots[match.slot]
                local fresh=raw and CM.row(raw,display_name)
                if not fresh or fresh.model_id~=target_model_id or CM.blocked(fresh,true) or not CM.sameVariant(config_item,fresh) then
                    CM.fail(selling,'Изменился слот '..match.slot..'. Обновите список продажи.')
                    return
                end
                match=fresh
                selling.current_idx = i
                local live={};for key,value in pairs(config_item)do live[key]=value end
                live.amount=tonumber(config_item.amount)
                if match.amount and live.amount then live.amount=math.min(live.amount,match.amount) end
                live.max_amount=match.amount
                selling.current_item = live
                selling.stage = 'waiting_input'
                selling.stageAt=CM.now()
                
                sampAddChatMessage("Выставляем: " .. display_name, -1)
                
                live.source_slot=match.slot
                selling.clickedSlot={slot=match.slot,item=match.model_id,amount=match.amount,available=match.available,blackout=match.blackout,is_use=match.is_use,hold=match.hold}
                if not sendMobileCEFClick(match.slot, match.model_id, match.amount)then
                    CM.fail(selling,'Не отправлен клик по слоту '..match.slot..'.')
                    return
                end
                
                while isCurrentSale() and (selling.stage=='waiting_input'or selling.stage=='waiting_result')do
                    wait(20)
                    if CM.now()-(selling.stageAt or 0)>CM.tradeTimeout then 
                        sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Таймаут окна ввода цены для: " .. display_name, -1)
                        CM.fail(selling, 'Продажа: сервер не ответил за 45 секунд. Товар: '..display_name..', этап: '..tostring(selling.stage)..'. Следующий товар не отправлен.')
                        return
                    end
                end
                
                if not isCurrentSale()then return end
                if selling.stage == 'next_item' then
                    items_exhibited = items_exhibited + 1
                    nextClickAt=CM.now()+math.max(200,tonumber(Prefs.cef_delay) or 250)/1000
                end
            end
        else
            skipped=skipped+1
            missing[#missing+1]=tostring(job.id or '?')
        end
    end
    
    if isCurrentSale() then
        if skipped>0 then
            print('[Central Market] confirmed='..items_exhibited..' skipped='..skipped..' mismatch='..mismatch..' ids='..table.concat(missing,','))
            _G.sampAddChatMessage('{FF0000}|{FFFFFF} Central Market Выставлено '..items_exhibited..' {C0C0C0}Пропущено в списке: '..skipped..' {FF0000}By {00FFFF}Edward',-1)
        end
        selling.stage = 'closing'
        sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Закрытие меню лавки...", -1)
        
        sendMobileCEFClose()
        local wait_close = 0
        while isCurrentSale() and wait_close < 3000 do
            wait(100)
            wait_close = wait_close + 100
        end
        if isCurrentSale()then selling.active=false;selling.stage='done';menu_open[0]=true end
    end
end

function sendMobileCEFPacket(subid, close_flag)
    local bs = raknetNewBitStream()
    raknetBitStreamWriteInt8(bs, 220)
    raknetBitStreamWriteInt8(bs, 66)
    raknetBitStreamWriteInt8(bs, subid)
    raknetBitStreamWriteBool(bs, close_flag)
    PK.send(bs)
    raknetDeleteBitStream(bs)
end

function sendMobileCEFClose()
    return PK.sendCommand('inventoryClose')
end
function startInventoryScan()
    CM.inventoryRevision=(CM.inventoryRevision or 0)+1
    if RunState.inventory_scan.active then return end
    CM.inventory={slots={},observed={},count=0,scanning=true}
    RunState.inventory_scan.active = true
    RunState.inventory_scan.stage = "waiting_user"
    RunState.inventory_scan.has_received_data = false
    RunState.inventory_scan.last_packet_time = 0
    RunState.inventory_scan.current_dialog_id = nil
    RunState.inventory_scan.seenSlots={}
    RunState.inventory_scan.seenCount=0
    RunState.inventory_scan.expectedSlots=nil
    RunState.inventory_scan.complete=false
    RunState.inventory_scan.domComplete=false

    sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Открываю инвентарь для сканирования...", -1)
    menu_open[0] = false
    lua_thread.create(function()
        if PK.invOpen then
            sendMobileCEFClose()
            local close_started = CM.now()
            while PK.invOpen and CM.now() - close_started < 3 do wait(50) end
            if PK.invOpen then
                RunState.inventory_scan.active = false
                menu_open[0] = true
                sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Инвентарь не закрылся. Повторите обновление.", -1)
                return
            end
        end
        local hidden,hideError=CM.prepareHide(RunState.inventory_scan)
        if not hidden then CM.fail(RunState.inventory_scan,hideError);return end
        local opened=PK.sendCommand('mobileHud.openInventory')
        local scan=RunState.inventory_scan

        local retried=false
        local start_time = CM.now()
        while RunState.inventory_scan.active do
            wait(25)
            local now = CM.now()
            if not scan.active then return end
            if scan.complete and PK.invOpen and CM.inventoryStats().quantityUnknown==0 then
                print('[Central Market] inventory slots='..scan.seenCount..' time='..(now-start_time))
                finishInventoryScan()
                break
            end
            if scan.has_received_data and PK.invOpen and (scan.complete or not scan.expectedSlots) then
                if scan.domComplete then finishInventoryScan();break end
                if not CM.dom and now-scan.last_packet_time>0.12 then
                    local ready,why=CM.beginDOM()
                    if not ready then CM.fail(scan,why);return end
                end
            end
            if not retried and not PK.invOpen and not scan.has_received_data and (not opened or now-start_time>1.5) then
                retried=true
                CM.issuingInventory=true
                pcall(sampSendChat,'/invent')
                CM.issuingInventory=false
            end
            if scan.complete and PK.invOpen and now-scan.last_packet_time>2 then
                finishInventoryScan()
                break
            end
            if now-start_time>5 then
                print('[Central Market] scan timeout slots='..scan.seenCount..' open='..tostring(PK.invOpen))
                CM.fail(scan,'Инвентарь получен не полностью. Повторите обновление.')
                return
            end
        end
    end)
end

function finishInventoryScan()
    RunState.inventory_scan.active = false
    CM.stopDOM()
    CM.inventory.scanning=nil
    stock_items=CM.inventoryRows()
    if CM.hide and CM.hide.owner==RunState.inventory_scan then CM.hide.closeSent=true end
    sendMobileCEFClose()
    
    if RunState.inventory_scan.current_dialog_id then
        sampSendDialogResponse(RunState.inventory_scan.current_dialog_id, 0, 0, "")
        RunState.inventory_scan.current_dialog_id = nil
    end
    
    local occupied={}
    for _,it in ipairs(stock_items)do if it.model_id and (not it.amount or it.amount>0)then occupied[#occupied+1]=it end end
    stock_items=occupied
    CM.inventoryRevision=(CM.inventoryRevision or 0)+1
    table.sort(stock_items, function(a, b) return (a.slot or 0) < (b.slot or 0) end)
    
    writeJsonToDisk(FILE_INVENTORY, stock_items)
    list_cache_sell.query = nil
    
    sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}Инвентарь считан: " .. #stock_items .. " слотов.", -1)
    
    local stats=CM.inventoryStats()
    if stats.quantityUnknown>0 then
        sampAddChatMessage('{FF0000}| {FFFF00}Central Market {FFFFFF}Количество не получено для '..stats.quantityUnknown..' слотов. Не удалось прочитать эти слоты из интерфейса. Очистите поиск в инвентаре и повторите обновление. {FF0000}By {00FFFF}Edward',-1)
    end
    menu_open[0] = true
end

function parseMobileCEF(msgId,json_str,action)
    local ok,data=true,json_str
    if type(data)=='string' then ok,data=pcall(cjson.decode,data) end
    if not ok or type(data)~='table'or type(data.items)~='table'then return end
    local inventory=RunState.inventory_scan;local sale=RunState.selling
    local isPlayerInventory=tonumber(data.type)==1
    local selling=sale.active and (sale.stage=='waiting_cef_data' or sale.stage=='running')and msgId==52
    if not isPlayerInventory and not selling then return end
    if isPlayerInventory then
        CM.updateInventory(data,action)
        if inventory.active then

            inventory.seenSlots=inventory.seenSlots or {};inventory.seenCount=inventory.seenCount or 0
            for _,raw in pairs(data.items)do
                local slot=type(raw)=='table'and tonumber(raw.slot)
                if slot and slot>=0 and slot<16384 and slot%1==0 and not inventory.seenSlots[slot]then inventory.seenSlots[slot]=true;inventory.seenCount=inventory.seenCount+1 end
            end
            local max=CM.inventory and CM.inventory.maxSlots
            if max then inventory.expectedSlots=max end
            inventory.complete=inventory.expectedSlots and inventory.seenCount>=inventory.expectedSlots or false
            inventory.stage='parsing';inventory.last_packet_time=CM.now();inventory.has_received_data=true
        elseif menu_open[0]and not selling and not CM.inventory.scanning and not CM.inventory.saleOnly then stock_items=CM.inventoryRows()end
    end
    if selling then
        sale.last_packet_time=CM.now()
    end
end

function processBuyingPage(dialog_text, dialog_id, style)
    RunState.buying_scan.current_dialog_id = dialog_id
    RunState.buying_scan.progress=(RunState.buying_scan.progress or 0)+1

    local next_page_idx = -1
    local current_idx = style==5 and -1 or 0
    
    local sorted_prefixes = {}
    for _, p in ipairs(QUALITY_TAGS) do table.insert(sorted_prefixes, p) end
    table.sort(sorted_prefixes, function(a, b) return #a > #b end)

    for line in dialog_text:gmatch("[^\r\n]+") do
        local clean = stripColorTags(line)
        
        if clean:find("Следующая страница") or clean:find("^%s*>") then
            next_page_idx = current_idx
        elseif not clean:find("Поиск предмета") and not clean:find("Поиск по категориям") and not clean:find("Предыдущая страница") then
            local raw_name, item_id = clean:match("^(.-)%s*%[(%d+)%]$")
            if raw_name and item_id then
                local name = raw_name
                
                for _, pfx in ipairs(sorted_prefixes) do
                    local safe_pfx = pfx:gsub("%.", "%%.")
                    if name:match("^" .. safe_pfx .. "%s+") then
                        name = name:sub(#pfx + 2)
                        break
                    end
                end
                
                table.insert(RunState.buying_scan.all_items, { 
                    name = normalizeItemLabel(name), 
                    index = tonumber(item_id),
                    accessory = raw_name:match('^Аксессуар%s')~=nil
                })
            end
        end
        current_idx = current_idx + 1
    end

    if next_page_idx ~= -1 then
        RunState.buying_scan.current_page = RunState.buying_scan.current_page + 1
        sampSendDialogResponse(dialog_id, 1, next_page_idx, "")
    else
        finishBuyingScan()
    end
end

function finishBuyingScan()
    local unique_items = {}
    local seen = {}
    for _, item in ipairs(RunState.buying_scan.all_items) do
        local key = item.name .. "_" .. item.index
        if not seen[key] then
            seen[key] = true
            table.insert(unique_items, item)
            name_lookup[tostring(item.index)] = item.name
        end
    end
    
    catalog_items = unique_items
    writeJsonToDisk(FILE_CATALOG, catalog_items)
    CM.history.indexReady=false;CM.history.indexSource=nil;CM.history.indexKey=nil;CM.history.index={}
    writeJsonToDisk(FILE_NAMES, name_lookup)
    
    sampAddChatMessage('{FF0000}| {FFFF00} Central Market {FFFFFF}База товаров обновлена: ' .. #catalog_items .. ' шт.', -1)
    list_cache_buy.query = nil
    
    if RunState.buying_scan.current_dialog_id then 
        sampSendDialogResponse(RunState.buying_scan.current_dialog_id, 0, 0, "") 
    end

    RunState.buying_scan.stage = 'closing'
    
    lua_thread.create(function()
        local start = CM.now()
        while RunState.buying_scan.active and RunState.buying_scan.stage == 'closing' do
            wait(100)
            if CM.now() - start > 1.5 then
                RunState.buying_scan.active = false
                menu_open[0] = true
                break
            end
        end
    end)
end

function stopBuyingScan()
    if RunState.buying_scan.current_dialog_id then 
        sampSendDialogResponse(RunState.buying_scan.current_dialog_id, 0, 0, "") 
    end
    sampAddChatMessage('{FF0000}| {FFFF00} Central Market {FFFFFF}Сканирование прервано', -1)
    
    RunState.buying_scan.stage = 'closing'
    lua_thread.create(function()
        local start = CM.now()
        while RunState.buying_scan.active and RunState.buying_scan.stage == 'closing' do
            wait(100)
            if CM.now() - start > 1.5 then
                RunState.buying_scan.active = false
                break
            end
        end
    end)
end

function watchShopProximity(state_getter, timeout_ms)
    local expected=state_getter()
    lua_thread.create(function()
        wait(timeout_ms or 6000)
        local st = state_getter()
        if st~=expected then return end
        if st.active and st.stage == 'waiting_dialog' then
            st.active = false
            menu_open[0] = true
            sampAddChatMessage("{FF0000}| {FFFF00} Central Market {FFFFFF}- Вы не рядом с лавкой, открыть диалог не удалось", -1)
        end
    end)
end

function sendDialogReplyDelayed(id, response, list_item, input_text)
    local delay = tonumber(Prefs.dialog_delay) or 0
    if delay <= 0 then
        sampSendDialogResponse(id, response, list_item, input_text)
    else
        lua_thread.create(function()
            wait(delay)
            sampSendDialogResponse(id, response, list_item, input_text)
        end)
    end
end

function writeJsonToDisk(path, data)
    local clean_path = path:gsub("\\", "/")
    
    if not doesDirectoryExist(ROOT_DIR) then lfs.mkdir(ROOT_DIR) end
    if not doesDirectoryExist(ROOT_DIR .. 'data') then lfs.mkdir(ROOT_DIR .. 'data') end
    
    local f = io.open(clean_path, "w")
    if f then f:write(cjson.encode(data)); f:close() end
end

function normalizeItemLabel(name)
    local original = name
    name = name:gsub("{%x%x%x%x%x%x}", ""):gsub("%[.-%]", ""):gsub("^[оеш]?[втг]%s+", "")
    return name:match("^%s*(.-)%s*$") or ""
end

function stripColorTags(text)
    if type(text) ~= 'string' or text == "" then return "" end
    return text:gsub("{%x%x%x%x%x%x}", ""):gsub("%[%x%x%x%x%x%x%]", ""):gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
end

function applyTplVars(text)
    if not text then return "" end
    local _, myId = sampGetPlayerIdByCharHandle(PLAYER_PED)
    local myName = LocalNickname or "Unknown"
    local vars = {
        ["{id}"] = tostring(myId),
        ["{name}"] = myName,
        ["{name_space}"] = myName:gsub("_", " "),
        ["{lvl}"] = tostring(sampGetPlayerScore(myId)),
        ["{time}"] = os.date("%H:%M")
    }
    return text:gsub("{(.-)}", function(k) return vars["{"..k.."}"] or "{"..k.."}" end)
end

function getTplDelayBuf(idx, delay)
    if not tpl_delay_bufs[idx] then tpl_delay_bufs[idx] = ffi.new('char[32]', tostring(delay or 60)) end
    return tpl_delay_bufs[idx]
end

function getTplBuf(idx, text)
    if not tpl_bufs[idx] then tpl_bufs[idx] = ffi.new('char[256]', text or "") end
    return tpl_bufs[idx]
end

function onScriptTerminate(script, quit)
    if script ~= thisScript() then return end
    CM.flushHistory(true)
    CM.stopDOM()
    CM.releaseHide(PK.invOpen)
    if CM.bridge then CM.bridge.close();CM.bridge=nil end
    if CM.archive then pcall(function() CM.archive:close() end);CM.archive=nil end
    for _,entry in pairs(CM.textures) do pcall(imgui.ReleaseTexture,entry.handle) end
    CM.textures={}
end

function events.onServerMessage(color,text)
    CM.recordTrade(text)
    CM.tradeMessage(text)
end

function events.onInitGame()
    RunState.buying.active=false;RunState.selling.active=false;CM.tradeDialog=nil
    CM.releaseHide(false)
    CM.copy.armed=false;CM.copy.stage='idle'
    CM.stopDOM()
    CM.resetInventory()
end

function events.onSendCommand(command)
    if CM.hide and not CM.issuingInventory and tostring(command):lower():match('^/?invent%s*$')then
        CM.hide.owner.active=false;CM.stopDOM();CM.releaseHide(true)
    end
end
