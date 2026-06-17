import { router } from '@kit.ArkUI';
import { BorrowStats, UserInfo } from '../model/DataModel';
import { ApiService } from '../service/ApiService';

@Entry
@Component
struct Profile {
  @State currentUser: UserInfo | null = null;
  @State isLoggedIn: boolean = false;
  @State stats: BorrowStats | null = null;

  aboutToAppear(): void {
    this.loadData();
  }

  onPageShow(): void {
    this.loadData();
  }

  private loadData(): void {
    const saved = AppStorage.get<string>('currentUser');
    if (saved) {
      this.currentUser = JSON.parse(saved) as UserInfo;
      this.isLoggedIn = true;
      this.loadStats();
    } else {
      this.currentUser = null;
      this.isLoggedIn = false;
      this.stats = null;
    }
  }

  private async loadStats(): Promise<void> {
    if (!this.currentUser) return;
    try {
      const result = await ApiService.getUserStats(this.currentUser.id);
      if (result.code === 200) {
        this.stats = result.data;
      }
    } catch (e) {
      console.error('加载统计失败');
    }
  }

  build() {
    Column() {
      // 顶部
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(24)
          .fontColor(['#FFFFFF'])
          .onClick(() => router.back())
        Text('个人中心')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .margin({ left: 8 })
        Blank()
      }
      .width('100%')
      .height(50)
      .padding({ left: 16, right: 16 })

      if (this.isLoggedIn && this.currentUser) {
        // 用户信息
        Column() {
          Circle()
            .width(70)
            .height(70)
            .fill('#FFFFFF33')
          Text(this.currentUser.name)
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .margin({ top: 12 })
          Text(`学号: ${this.currentUser.student_id}`)
            .fontSize(14)
            .fontColor('#FFFFFFCC')
            .margin({ top: 4 })
        }
        .width('100%')
        .padding({ top: 20, bottom: 30 })
        .linearGradient({
          direction: GradientDirection.Right,
          colors: [['#1976D2', 0.0], ['#2196F3', 1.0]]
        })

        // 统计卡片
        if (this.stats) {
          Row() {
            this.StatItem('借阅中', this.stats.borrowed.toString(), '#2196F3')
            this.StatItem('已归还', this.stats.returned.toString(), '#4CAF50')
            this.StatItem('已逾期', this.stats.overdue.toString(), '#FF5252')
            this.StatItem('总计', this.stats.total.toString(), '#FF9800')
          }
          .width('90%')
          .padding(20)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
          .shadow({ radius: 4, color: '#1A000000', offsetY: 2 })
          .margin({ top: -20 })
        }

        // 功能列表
        Column() {
          this.MenuRow('借阅记录', () => router.pushUrl({ url: 'pages/MyBorrow' }))
          Divider().color('#F0F0F0')
          this.MenuRow('我的收藏', () => router.pushUrl({ url: 'pages/Favorites' }))
          Divider().color('#F0F0F0')
          this.MenuRow('图书推荐', () => router.pushUrl({ url: 'pages/BookRecommend' }))
          Divider().color('#F0F0F0')
          this.MenuRow('安全问题设置', () => router.pushUrl({ url: 'pages/SecurityQuestions' }))
        }
        .width('90%')
        .backgroundColor('#FFFFFF')
        .borderRadius(12)
        .margin({ top: 20 })

        Button('退出登录')
          .width('90%')
          .height(45)
          .margin({ top: 30 })
          .backgroundColor('#FF5252')
          .onClick(() => {
            AppStorage.delete('currentUser');
            AppStorage.delete('authToken');
            ApiService.logout();
            router.back();
          })
      } else {
        Column() {
          Circle()
            .width(70)
            .height(70)
            .fill('#FFFFFF33')
          Text('未登录')
            .fontSize(20)
            .fontColor('#FFFFFF')
            .margin({ top: 12 })
        }
        .width('100%')
        .padding({ top: 40, bottom: 40 })
        .linearGradient({
          direction: GradientDirection.Right,
          colors: [['#1976D2', 0.0], ['#2196F3', 1.0]]
        })

        Text('请先登录查看个人信息')
          .fontSize(16)
          .fontColor('#999999')
          .margin({ top: 40 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }

  @Builder StatItem(label: string, value: string, color: string) {
    Column() {
      Text(value)
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(color)
      Text(label)
        .fontSize(12)
        .fontColor('#999999')
        .margin({ top: 4 })
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder MenuRow(title: string, action: () => void) {
    Row() {
      Text(title)
        .fontSize(16)
        .fontColor('#333333')
      Blank()
      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(18)
        .fontColor(['#CCCCCC'])
    }
    .width('100%')
    .height(50)
    .padding({ left: 16, right: 16 })
    .onClick(action)
  }
}
