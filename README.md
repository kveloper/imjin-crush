# 임진크러시

2026년 정상혁 제작 · 배민 을지로체 사용

[웹에서 임진크러시 실행](https://kveloper.github.io/imjin-crush/) · WebGL 2 지원 브라우저 권장

| 포털 등록 항목 | 값 |
| --- | --- |
| 게임 이름 | 임진크러시 |
| 저장소 | `kveloper/imjin-crush` |
| 웹 실행 URL | https://kveloper.github.io/imjin-crush/ |

## 개발 환경과 실행

[Godot 4.7.2 stable 표준판](https://godotengine.org/download/archive/4.7.2-stable/)에서 저장소 루트의 `project.godot`을 열고 리소스 가져오기가 끝나면 F5를 누릅니다. 시작 장면은 `main.tscn`이며 GDScript와 GL Compatibility 렌더러를 사용합니다.

- `src/game.gd`는 화면과 입력, `src/battle.gd`는 전투 규칙과 적장 수치, `src/art.gd`는 공통 그래픽을 담당합니다.
- `assets/`에는 이미지, 아이콘, 글꼴이 있고 `audio/`에는 효과음 11개가 있습니다. 원본과 함께 `*.import`, `*.uid`, `export_presets.cfg`도 버전 관리합니다.
- 배경음악은 없습니다. 효과음을 다시 합성할 때만 `tests/sfx.py`와 NumPy가 필요합니다.

## 로컬 웹 빌드

Godot 편집기의 **Editor → Manage Export Templates**에서 4.7.2용 내보내기 템플릿을 설치합니다. PowerShell 7과 `python` 명령으로 실행할 수 있는 Python 3이 필요합니다. 웹 빌드는 Python 표준 라이브러리만 사용합니다.

저장소 루트에서 PowerShell 7로 실행합니다. 아래 예시는 Godot 실행 파일이 PATH에 등록된 경우입니다.

```powershell
./tests/build.ps1 -Godot godot -WebOnly
python -m http.server 8000 --bind 127.0.0.1 --directory build/web
```

[로컬 게임](http://127.0.0.1:8000/imjin-crush/)을 열고 테스트가 끝나면 Ctrl+C로 서버를 종료합니다. Windows에서 기본 위치에 콘솔 실행 파일이 있으면 `./tests/build.ps1 -WebOnly`만 사용해도 됩니다. 다른 위치라면 다음처럼 지정합니다.

```powershell
./tests/build.ps1 -Godot "C:\Tools\Godot_v4.7.2-stable_win64_console.exe" -WebOnly
```

Windows 기본 실행 파일 경로는 `$HOME\Documents\Godot\Godot_v4.7.2-stable_win64_console.exe`입니다. 기존 프로젝트처럼 `.build/templates/web_nothreads_release.zip`을 두면 Windows 빌드 스크립트가 이 폴더의 템플릿을 우선 사용합니다.

스크립트가 리소스를 가져오고 Web 프리셋으로 내보낸 뒤 `tests/package.py`로 한국어 안내와 로딩 로고를 적용하고 필수 파일을 확인합니다. `build/web/imjin-crush/` 바로 아래에 `index.html`이 생성됩니다. 이 파일은 HTTP로 실행합니다.

Windows에서 `-WebOnly`를 생략하면 Windows용 템플릿도 필요합니다. 이때 `build/windows/임진크러시.exe`, `build/ImjinCrush-Web.zip`, `build/임진크러시.html`도 생성됩니다. 단일 HTML은 서버 없이 최신 Chrome 또는 Edge에서 열 수 있습니다. `build/`, `.build/`, `.godot/`는 Git에서 제외합니다.

## GitHub Pages 배포

1. 처음 전환할 때 **main에 푸시하기 전에** [저장소의 Pages 설정](https://github.com/kveloper/imjin-crush/settings/pages)에서 **Settings → Pages → Build and deployment → Source**를 **GitHub Actions**로 지정합니다. 별도 워크플로 템플릿은 만들 필요가 없습니다.
2. 소스와 [배포 워크플로](.github/workflows/deploy.yml)를 포함한 변경 사항을 `main`에 푸시하면 자동 실행됩니다. 수동 실행은 **Actions → Deploy Godot Web to Pages → Run workflow**에서 브랜치 `main`을 선택합니다. 다른 브랜치의 수동 실행은 건너뜁니다.
3. **Actions**에서 `build`와 `deploy`의 성공을 확인한 뒤 [게임 페이지](https://kveloper.github.io/imjin-crush/)를 엽니다.

GitHub 호스팅 Ubuntu 24.04 러너에서 Python 3.12, Godot 4.7.2와 단일 스레드 웹 템플릿을 설치합니다. 러너에 포함된 PowerShell 7로 로컬과 같은 웹 빌드를 실행하고 `tests/play.gd`를 통과하면 웹 폴더의 내용만 Pages 아티팩트로 업로드합니다. 배포 작업은 이 아티팩트를 `github-pages` 환경에 직접 게시합니다.

빌드와 테스트가 실패하면 배포를 건너뛰므로 기존 배포가 유지됩니다. 실행 중인 배포는 끝까지 진행하고 대기 중인 실행은 최신 한 건만 유지합니다. 빌드에는 `contents: read`, 배포에는 `pages: write`와 `id-token: write`만 부여합니다. 별도 PAT나 `gh-pages` 브랜치는 필요 없습니다.

### 웹 호환성과 포털 연결

리소스는 `index.html` 기준 상대 경로로 불러옵니다. CSS는 HTML에 포함되고 게임 이미지, 글꼴과 효과음은 PCK에 들어갑니다. WASM은 `application/wasm`으로 제공해야 합니다. 단일 스레드 빌드라서 COOP·COEP 응답 헤더가 필요하지 않습니다. PWA와 서비스 워커는 사용하지 않습니다.

포털은 별도 저장소에서 관리합니다. iframe으로 연결할 때는 끝에 슬래시가 있는 게임 URL을 사용하고 전체 화면을 허용합니다. 브라우저에 따라 소리는 첫 클릭이나 터치 후에 재생됩니다.

```html
<iframe src="https://kveloper.github.io/imjin-crush/" title="임진크러시"
        allow="fullscreen; autoplay" allowfullscreen></iframe>
```

## 플레이

옆 칸으로 보석을 끌거나 이웃한 두 보석을 차례로 누릅니다. 같은 보석을 가로나 세로로 3개 이상 맞춰 적장을 쓰러뜨리세요. 6초간 기다리면 교환 힌트가 표시됩니다. 가로 화면은 왼쪽 적장, 가운데 게임판, 오른쪽 이순신 순입니다. 세로 화면에서는 두 초상화 아래에 게임판이 있습니다.

- 적장의 체력 아래 주황색 공격 게이지가 가득 차면 표시된 피해를 받습니다. 남은 시간이 3초 이하면 붉게 빛납니다. 적은 보석을 고르거나 연쇄가 진행되는 동안에도 공격합니다. 일시 정지와 도움말을 열면 공격 시계가 멈춥니다.
- 공격 간격은 한산도 15초, 안골포 14초, 정유재란 13초, 명량 12초, 노량 9초입니다. 명량의 화상 피해 36은 정기 공격에 포함됩니다. 정유재란의 쇠사슬은 교환에 두 번 성공하면 풀립니다.
- 4개 이상을 이으면 빛나는 스킬 보석이 남습니다. 5개 이상은 수자 보석도 줍니다. 교차하는 줄은 겹치는 칸을 한 번만 셉니다.
- 수자 보석은 아래쪽 중앙에 모입니다. 셋이 맞으면 수군 총공세가 3회 발동하고 체력 250을 회복합니다.
- 분노의 공격 보너스는 최대 +110%입니다. 최대치에서 분노를 다시 맞추면 백병전으로 전환됩니다.
- 왼쪽 위 물음표에서 보석과 적장별 공략을 읽을 수 있습니다. 오른쪽 위 일시 정지 메뉴에서 음향과 전체 화면을 전환합니다. PC에서는 Esc로 일시 정지하고 F11로 전체 화면을 전환합니다.
- 클리어하면 다음 해전이 열립니다. 가장 멀리 연 해전과 음소거 설정은 기기 또는 브라우저별로 보관합니다. 브라우저의 저장소 사용 제한에 따라 진행이 저장되지 않을 수 있습니다. 전투 도중의 보석 배치와 체력은 저장하지 않습니다.

전투 양상과 무장들의 초상화는 허구입니다. 실제 역사적 사실은 수업 시간에 배우세요.

## 원본 프로젝트의 검증 기록

- `tests/play.gd`는 5개 해전에서 터치와 마우스, 드래그와 순차 선택으로 총 529회 교환을 테스트했습니다. 입력 대기 중 공격, 연쇄 중 피격, 일시 정지, 도움말, 패배와 재도전, 스킬, 분노 초과, 총공세도 확인했습니다.
- `tests/sim.gd`는 각 해전과 전략별로 150회씩 총 2,250회 모의 전투를 진행했습니다. 교환 전 2.5초와 연쇄 연출 시간을 반영했습니다. 45%의 확률로 즉시 맞출 수 있는 수가 크거나 특수 보석을 포함한 교환을 선호하고 나머지는 무작위로 고른 경우, 전투별 승률은 순서대로 100%, 100%, 98%, 82%, 67%였습니다. 실제 학생 대상 플레이 테스트는 진행하지 않았습니다.
- 두 테스트는 별도 테스트용 사용자 폴더를 설정한 뒤 Godot 콘솔 실행 파일에 `--headless -s tests/play.gd` 또는 `--headless -s tests/sim.gd`를 전달해 실행합니다. 입력 테스트는 게임의 진행 정보도 씁니다.
- Windows 64비트에서 실행 파일 로딩과 종료를, Chrome에서 서버용 웹 버전과 로컬 HTML의 시작 및 조작을 점검했습니다. 모바일은 브라우저의 세로 화면과 터치 에뮬레이션을 사용했습니다.

[Godot Engine 라이선스](https://godotengine.org/license/)
