# 모바일 앱(Flutter) 디버깅 및 프로파일링 환경 보고서

## 1. 문서 개요

| 항목 | 내용 |
|---|---|
| 작성일자 | 2026년 11월 26일 |
| 작성자 / 담당팀 | 팀원 A / Self-Infinity |
| 목적 | macOS 기반 Android 실기기(Wi-Fi 무선 디버깅) 연결 환경에서 Flutter 앱(Self-Infinity) 디버깅 및 성능 프로파일링 기준 수립 |

## 2. 개발 호스트(PC) 하드웨어 및 OS 사양

| 항목 | 세부 사양 (권장/기준치) | 실제 환경 | 비고 |
|---|---|---|---|
| 운영체제 (OS) | Windows 11 Pro (64-bit) | macOS 26.4.1 (25E253), arm64 | Windows 대신 macOS 환경 |
| CPU | Intel i7 / Ryzen 7 이상 (8코어+) | Apple M1 Pro (10코어) | |
| 메모리 (RAM) | 32GB 이상 (최소 16GB) | 32GB 통합 메모리 | |
| 저장장치 | NVMe SSD (여유 50GB 이상) | 1TB SSD (여유 약 475GB) | |
| 연결 인터페이스 | USB 3.2 Gen1 이상 직결 | USB-C로 최초 RSA 인증 후 `adb tcpip 5555`로 Wi-Fi 무선 디버깅 전환 | 무선 환경이라 측정값 변동 가능 |

## 3. 소프트웨어 및 SDK 버전 명세

| 항목 | 버전 |
|---|---|
| Flutter SDK | 3.47.5 (Stable, framework 6a19cca564, 2026-09-17) |
| Dart SDK | 3.13.4 (Flutter 내장) |
| IDE | VS Code (Android Studio 미사용, Android SDK Command-line Tools를 Homebrew로 설치) |
| JDK | Temurin 17.0.12 |
| Android SDK | platform android-36 / build-tools 36.0.0 / NDK 28.2.13676358 |
| Compile / Target SDK | 36 / 36 (Min SDK 24, Flutter 기본값) |
| Android Gradle Plugin (AGP) | 9.1.0 / Kotlin Gradle Plugin 2.4.0 |
| ADB | 1.0.41 (Platform-Tools 37.0.3) |
| 프로파일링 도구 | Flutter DevTools 2.60.0 (Performance, Memory 탭) |
| 렌더링 엔진 | Impeller (DevTools Performance 탭 표시) |
| 대상 앱 | Self-Infinity, applicationId `com.yonsei.gai3008.selfinfinity`, 버전 1.0.0+1 |

## 4. 테스트 모바일 기기(Target Device) 하드웨어 정보

| 구분 | 항목 | 기입 내용 | 확인 방법 |
|---|---|---|---|
| 기기 식별 | 제조사 / 모델명 | Samsung Galaxy S24 / SM-S9210 | `adb shell getprop ro.product.model` |
| OS 정보 | Android 버전 / API 레벨 | Android 17 / API 37 | `getprop ro.build.version.release` / `.sdk` |
| 하드웨어 | AP (칩셋) | Snapdragon 8 Gen 3 (SM8650, pineapple) | `getprop ro.board.platform` / `ro.soc.model` |
| 하드웨어 | RAM 용량 | 12GB (MemTotal 11,350,640 kB) | `adb shell cat /proc/meminfo` |
| 디스플레이 | 해상도 / 주사율 | 1080x2340 (FHD+), 480dpi (현재 420dpi 설정) / 최대 120Hz | `adb shell wm size` / `wm density` |
| 연결 상태 | 연결 방식 / 네트워크 | Wi-Fi 무선 디버깅 172.24.98.128:5555 (학교 Wi-Fi) | `adb devices -l` |

## 5. 디버깅 및 프로파일링 사전 점검 체크리스트

- [x] 개발자 옵션 활성화, USB 디버깅 허용 및 PC RSA 키 지문 승인 완료 (이후 무선 디버깅으로 전환)
- [x] 실행 모드 분리 원칙
  - Debug 모드 (`flutter run`): 기능 오류 추적 및 Hot Reload 용도 (성능 측정 제외)
  - Profile 모드 (`flutter run --profile`): 프레임 드랍, 렌더링, 메모리 측정 시 적용
- [x] `flutter doctor -v`: Flutter / Android toolchain / Connected device 모두 [✓], SM S9210 정상 인식 (Xcode 항목 [!]는 iOS 전용으로 Android 측정과 무관)
- [ ] 백그라운드 앱 종료 및 배터리 절전 모드 해제 확인

## 6. 초기 프로파일링 기준 지표 (Baseline)

| 지표 | 측정값 | 측정 방법 |
|---|---|---|
| 앱 초기 구동 시간 (Cold Start) | **435 ms** | Profile 빌드, `adb shell am start -W`, Activity 기준 TotalTime |
| 평균 프레임 렌더링 시간 | **UI 약 2.5 ms / Raster 약 4.5 ms** (최대 약 7.5 ms) | DevTools Performance › Flutter frames (프레임 11091–11134 구간) |
| 프레임 속도 / Jank | **평균 120 FPS, Jank(slow frame) 0건** | 같은 구간, 모든 프레임이 120Hz 기준 8.3 ms 이내 |
| 유휴 상태 메모리 점유율 | **RSS 약 425 MB (434,808 kB) / Dart Heap 18.2 MB** | RSS: `adb shell dumpsys meminfo com.yonsei.gai3008.selfinfinity` (TOTAL RSS) · Dart Heap: DevTools Memory › Profile Memory (All Classes) |

### 측정 결과 해석

- **프레임**: UI·Raster 모두 120Hz 예산(8.3 ms) 안에 있고 빨간 Jank 막대가 없다. 현재 화면 기준으로 렌더링 병목은 없다.
- **메모리**: Dart Heap은 18.2 MB로 작다. 가장 큰 클래스는 `SkillNode`(172개, 13.4 KB), `SkillPoint`(188개), `LifeNode`(88개)로 인생 나무 데이터다. RSS 약 425 MB 중 대부분은 Dart 바깥이다. 같은 측정에서 PSS 322 MB, 그중 Graphics 약 114 MB, Native Heap 약 68 MB였다. 첫 화면 로봇 프레임 이미지(webp 126장) 디코딩과 Impeller GPU 메모리가 주된 원인으로 보인다.
- **메모리 추이**: DevTools Memory 차트에서 측정 구간 동안 약 30–35 MB 수준으로 평탄했다. 시간에 따라 증가하는 누수 패턴은 보이지 않았다.

### 비고

- Wi-Fi 무선 디버깅 환경이라 DevTools 샘플링에 지연이나 변동이 있을 수 있다.
- 프레임 시간은 DevTools 차트(눈금 0/3/8/13 ms)를 읽은 근사값이다. 정확한 평균은 Performance 탭의 데이터 내보내기로 확인할 수 있다.
- 다음 측정 과제: 로봇 프레임을 화면을 떠날 때 해제하거나 해상도를 낮췄을 때 RSS가 얼마나 줄어드는지 비교한다.
