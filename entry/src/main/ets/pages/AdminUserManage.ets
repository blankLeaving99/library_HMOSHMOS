import { router } from '@kit.ArkUI';
import { UserInfo } from '../model/DataModel';
import { ApiService } from '../service/ApiService';

@Entry
@Component
struct AdminUserManage {
  @State users: UserInfo[] = [];
  @State isLoading: boolean = true;
  @State toastMsg: string = '';

  aboutToAppear(): void {
    this.loadUsers();
  }

  onPageShow(): void {
    this.loadUsers();
  }

  private async loadUsers(): Promise<void> {
    this.isLoading = true;
    try {
      const result = await ApiService.getAllUsers();
      if (result.code === 200) { this.users = result.data; }
    } catch (e) { /* ignore */ }
    this.isLoading = false;
  }

  private async resetPassword(user: UserInfo): Promise<void> {
    try {
      const result = await ApiService.adminResetPassword(user.id);
      if (result.code === 200) {
        this.toastMsg = `已将 ${user.name} 的密码重置成功，请通知用户使用新密码登录`;
      } else {
        this.toastMsg = result.message || '重置失败';
      }
    } catch (e) {
      this.toastMsg = '网络错误';
    }
    setTimeout(() => { this.toastMsg = ''; }, 3000);
  }

  private async toggleVip(user: UserInfo): Promise<void> {
    const newVipState = user.is_vip !== 1;
    try {
      const result = await ApiService.adminSetVip(user.id, newVipState);
      if (result.code === 200) {
        this.toastMsg = newVipState ? `已将 ${user.name} 设置为VIP` : `已取消 ${user.name} 的VIP`;
        this.loadUsers();
      } else {
        this.toastMsg = result.message || '操作失败';
      }
    } catch (e) {
      this.toastMsg = '网络错误';
    }
    setTimeout(() => { this.toastMsg = ''; }, 3000);
  }

  build() {
    Stack() {
      Column() {
        Row() {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor(['#FFFFFF'])
            .onClick(() => router.back())
          Text('用户管理').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').margin({ left: 8 })
          Blank()
          Text(`共${this.users.length}人`).fontSize(14).fontColor('#FFFFFFDD')
        }.width('100%').height(50).padding({ left: 16, right: 16 })
          .linearGradient({ direction: GradientDirection.Right, colors: [['#2E7D32', 0.0], ['#4CAF50', 1.0]] })

        if (this.isLoading) {
          Column() { LoadingProgress().width(50).height(50) }.layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          List({ space: 10 }) {
            ForEach(this.users, (user: UserInfo) => {
              ListItem() {
                Row() {
                  Circle().width(45).height(45)
                    .fill(user.role === 'admin' ? '#E6510015' : '#2196F315')
                  Column() {
                    Row() {
                      Text(user.name).fontSize(16).fontWeight(FontWeight.Bold)
                      if (user.role === 'admin') {
                        Text('管理员').fontSize(11).fontColor('#FFFFFF').backgroundColor('#E65100')
                          .borderRadius(4).padding({ left: 6, right: 6, top: 2, bottom: 2 }).margin({ left: 8 })
                      }
                      if (user.is_vip === 1) {
                        Text('VIP').fontSize(11).fontColor('#FFFFFF').backgroundColor('#FF9800')
                          .borderRadius(4).padding({ left: 6, right: 6, top: 2, bottom: 2 }).margin({ left: 8 })
                      }
                    }
                    Text(`学号: ${user.student_id}`).fontSize(13).fontColor('#666666').margin({ top: 4 })
                    Text(`手机: ${user.phone || '未设置'}`).fontSize(12).fontColor('#999999').margin({ top: 2 })
                  }.alignItems(HorizontalAlign.Start).margin({ left: 12 }).layoutWeight(1)

                  // 操作按钮（仅普通用户显示）
                  if (user.role !== 'admin') {
                    Column() {
                      Button(user.is_vip === 1 ? '取消VIP' : '设为VIP')
                        .fontSize(11).height(28).borderRadius(14)
                        .backgroundColor(user.is_vip === 1 ? '#9E9E9E' : '#FF9800')
                        .onClick(() => this.toggleVip(user))
                      Button('重置密码')
                        .fontSize(11).height(28).borderRadius(14)
                        .backgroundColor('#2196F3')
                        .margin({ top: 4 })
                        .onClick(() => this.resetPassword(user))
                    }
                  }
                }.width('100%').padding(12).borderRadius(10).backgroundColor('#FFFFFF')
                  .shadow({ radius: 3, color: '#1A000000', offsetY: 1 })
              }
            })
          }.width('100%').layoutWeight(1).padding({ left: 16, right: 16, top: 12 })
        }

        // 底部导航栏
        this.AdminNavBar(3)
      }.width('100%').height('100%').backgroundColor('#F5F5F5')

      // Toast 提示
      if (this.toastMsg) {
        Text(this.toastMsg)
          .fontSize(14).fontColor('#FFFFFF').padding({ left: 20, right: 20, top: 10, bottom: 10 })
          .borderRadius(20).backgroundColor('#33333399')
          .position({ x: '50%', y: '50%' })
          .translate({ x: '-50%', y: '-50%' })
      }
    }.width('100%').height('100%')
  }

  // 管理员底部导航栏
  @Builder AdminNavBar(activeIndex: number) {
    Row() {
      this.NavItem('📊', '数据', 0, activeIndex === 0, () => router.pushUrl({ url: 'pages/AdminAnalytics' }))
      this.NavItem('📚', '图书', 1, activeIndex === 1, () => router.pushUrl({ url: 'pages/AdminBookManage' }))
      this.NavItem('📋', '借阅', 2, activeIndex === 2, () => router.pushUrl({ url: 'pages/AdminBorrowManage' }))
      this.NavItem('👥', '用户', 3, activeIndex === 3, () => {})
    }.width('100%').height(55).backgroundColor('#FFFFFF')
      .borderWidth({ top: 0.5 }).borderColor('#E0E0E0')
  }

  @Builder NavItem(emoji: string, label: string, index: number, isActive: boolean, action: () => void) {
    Column() {
      Text(emoji).fontSize(20)
      Text(label).fontSize(11).fontColor(isActive ? '#2E7D32' : '#999999')
        .fontWeight(isActive ? FontWeight.Bold : FontWeight.Normal)
    }.layoutWeight(1).height('100%').justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    .onClick(action)
  }
}
