import { router } from '@kit.ArkUI';
import { SystemStats } from '../model/DataModel';
import { ApiService } from '../service/ApiService';

@Entry
@Component
struct AdminDashboard {
  @State stats: SystemStats | null = null;
  @State isLoading: boolean = true;

  aboutToAppear(): void {
    this.loadStats();
  }

  onPageShow(): void {
    this.loadStats();
  }

  private async loadStats(): Promise<void> {
    this.isLoading = true;
    try {
      const result = await ApiService.getSystemStats();
      if (result.code === 200) {
        this.stats = result.data;
      }
    } catch (e) {
      console.error('加载统计失败');
    }
    this.isLoading = false;
  }

  build() {
    Column() {
      // 顶部
      Row() {
        Text('管理后台')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 40, bottom: 20 })
      .linearGradient({ direction: GradientDirection.Right, colors: [['#1565C0', 0.0], ['#1976D2', 1.0]] })

      if (this.isLoading) {
        Column() { LoadingProgress().width(50).height(50) }
          .layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.stats) {
        Scroll() {
          Column() {
            // 统计卡片网格
            Row() {
              this.StatCard('📚', '图书总数', this.stats.totalBooks.toString(), '#1565C0')
              this.StatCard('👥', '用户总数', this.stats.totalUsers.toString(), '#2E7D32')
            }.width('100%')

            Row() {
              this.StatCard('📖', '借阅中', this.stats.borrowedCount.toString(), '#E65100')
              this.StatCard('⏰', '已逾期', this.stats.overdueCount.toString(), '#C62828')
            }.width('100%')

            Row() {
              this.StatCard('✅', '已归还', this.stats.returnedCount.toString(), '#2E7D32')
              this.StatCard('📊', '总借阅', this.stats.totalBorrows.toString(), '#6A1B9A')
            }.width('100%')

            // 快捷操作
            Text('快捷操作')
              .fontSize(18).fontWeight(FontWeight.Bold)
              .width('100%').margin({ top: 20, left: 4 })

            Row() {
              this.ActionBtn('📊 数据分析', '#1565C0', () => router.pushUrl({ url: 'pages/AdminAnalytics' }))
              this.ActionBtn('📚 图书管理', '#1976D2', () => router.pushUrl({ url: 'pages/AdminBookManage' }))
            }.width('100%').margin({ top: 12 })

            Row() {
              this.ActionBtn('📋 借阅管理', '#E65100', () => router.pushUrl({ url: 'pages/AdminBorrowManage' }))
              this.ActionBtn('👥 用户管理', '#2E7D32', () => router.pushUrl({ url: 'pages/AdminUserManage' }))
            }.width('100%').margin({ top: 8 })

            Row() {
              this.ActionBtn('退出登录', '#C62828', () => {
                AppStorage.delete('currentUser');
                AppStorage.delete('authToken');
                ApiService.logout();
                router.back();
              })
            }.width('100%').margin({ top: 8 })
          }.width('100%').padding(16)
        }.layoutWeight(1)
      }
    }.width('100%').height('100%').backgroundColor('#F5F5F5')
  }

  @Builder StatCard(emoji: string, label: string, value: string, color: string) {
    Column() {
      Text(emoji).fontSize(28)
      Text(value).fontSize(28).fontWeight(FontWeight.Bold).fontColor(color).margin({ top: 8 })
      Text(label).fontSize(13).fontColor('#666666').margin({ top: 4 })
    }
    .layoutWeight(1)
    .padding(16)
    .margin(4)
    .borderRadius(12)
    .backgroundColor('#FFFFFF')
    .alignItems(HorizontalAlign.Center)
    .shadow({ radius: 4, color: '#1A000000', offsetY: 2 })
  }

  @Builder ActionBtn(title: string, color: string, action: () => void) {
    Button(title)
      .layoutWeight(1)
      .height(45)
      .margin(4)
      .fontSize(15)
      .backgroundColor(color)
      .borderRadius(8)
      .onClick(action)
  }
}
