# 자라는 밈: PC에서 테스트하는 방법

## 처음 한 번만

1. **Roblox Studio**를 설치하고 로그인합니다.
2. **Rojo**를 설치합니다.
   - Studio 플러그인: Studio 위쪽 메뉴에서 `Plugins` → `Manage Plugins` → 검색창에 `Rojo` 입력 → 설치합니다.
   - 명령어 도구: https://github.com/rojo-rbx/rojo/releases 에서 `rojo-7.6.1-windows-x86_64.zip`(맥이면 macos)을 받아 압축을 풉니다. 안에 있는 `rojo.exe`를 이 저장소 폴더에 넣어 두면 됩니다.
3. **GitHub Desktop**에서 `netsoonia1020-hue/growing-meme`를 Clone합니다. 그다음 위쪽의 `Current branch`를 눌러 `claude/youthful-hypatia-fyutv5`로 바꿉니다.
4. Studio에서 `Baseplate`로 새 장소를 만들고 저장합니다(파일 이름은 아무거나 괜찮습니다). 기본으로 들어 있는 `Baseplate` 파트는 지워 주세요.
5. Studio에서 `Home` → `Game Settings` → `Security`로 가서 **Enable Studio Access to API Services**를 켭니다. 저장 기능(ProfileStore) 테스트에 필요합니다.

## 테스트할 때마다

1. GitHub Desktop에서 `Fetch origin`을 누른 뒤 `Pull`로 최신 코드를 받습니다.
2. 저장소 폴더에서 터미널(명령 프롬프트)을 열고 아래 명령을 실행합니다.

```bash
rojo serve
```

3. Studio에서 `Plugins` → `Rojo` → `Connect`를 누릅니다. 코드가 Studio 안으로 들어옵니다.
4. `Play`(F5)를 누릅니다.

## 확인할 것 (혼자)

- 맵 가운데 밈 행진로가 있고, 양쪽에 기지가 4개씩 모두 8개 보이는지
- 2초쯤 뒤에 화면 아래에 보라색 안내 바가 뜨고, 노란 화살표가 무료 밈을 가리키는지
- 무료 밈을 사면 내 기지 칸에 나타나는지 (안내 2/5)
- 노란 수금판을 밟으면 코인이 오르는지 (안내 3/5)
- 10~20초 뒤에 NPC 기지(말랑 캠프 등) 3개가 생기는지
- NPC 기지에 들어가 밈 앞에서 E를 1.5초 누르면 밈을 머리 위에 드는지
- 들고 내 기지로 돌아오면 내 밈이 되는지, 파란 경비 로봇에 닿으면 밈이 돌아가는지
- 입구의 빨간 버튼으로 잠그면 레이저 문이 켜지는지

### 성장을 빨리 보는 방법

3분 기다리지 않으려면, Play 중에 `View` → `Command Bar`를 열고 **Server** 쪽에서 아래를 실행합니다(1초에 60초씩 자랍니다).

```lua
workspace:SetAttribute("GROW_SPEED", 60)
```

원래대로 돌리려면 `workspace:SetAttribute("GROW_SPEED", nil)`을 실행합니다.

### 게임패스를 사지 않고 시험해 보는 방법 (Studio에서만 동작)

Command Bar(Server)에서 아래를 실행합니다. `AutoCollect` 자리에 `SpeedShoes`, `VipBase`, `RemoteShop`을 넣어도 됩니다.

```lua
require(game.ServerScriptService.Server.Services.MonetizationService).debugGrant(game.Players:GetPlayers()[1], "AutoCollect")
```

## 확인할 것 (2명)

`Test` 탭 → `Clients and Servers`에서 인원을 2로 하고 `Start`를 누르면 창이 3개 뜹니다(서버 1, 플레이어 2).

- 한 명이 다른 사람 기지에서 밈을 훔칠 수 있는지 (처음 접속한 사람은 10분 동안 보호되어 "보호 중" 메시지가 나와야 정상입니다. 빨리 보려면 Server 창 Command Bar에서 `for _,b in require(game.ServerScriptService.Server.Services.BaseService).bases do b.protectedUntil = 0 end`를 실행하세요)
- 주인이 도둑을 터치하면 밈이 돌아오는지
- 밈을 든 채로 창을 닫으면 밈이 주인에게 돌아가는지
- 두 사람이 행진로의 같은 밈을 동시에 사려고 하면 한 명만 사지는지

## 출시 전에: 게임패스와 상품 만들기

1. https://create.roblox.com 에서 게임을 고르고 `Monetization` → `Passes`에서 패스 4개를 만듭니다: 자동 수금 149, 빠른 신발 99, VIP 기지 249, 원격 상점 199 (로벅스).
2. `Developer Products`에서 상품 5개를 만듭니다: 서버 행운 15분 99, 성장 부스트 30분 79, 코인 조금 49, 코인 많이 149, 코인 산더미 399.
3. 각각의 ID 숫자를 저에게 알려 주시면 `src/shared/Config/Products.luau`의 `id = 0` 자리에 넣겠습니다. ID가 0인 항목은 상점에서 "곧 열려요"로만 보입니다.

## 문제가 생기면

`View` → `Output` 창에 빨간 글씨가 보이면, 그 내용을 복사하거나 화면을 찍어서 보내 주세요.
