import { router } from '@kit.ArkUI';
import { BorrowRecord } from '../model/DataModel';
import { ApiService } from '../service/ApiService';

@Entry
@Component
struct AdminBorrowManage {
  @State allRecords: BorrowRecord[] = [];
  @State records: BorrowRecord[] = [];
  @State isLoading: boolean = true;
  @State currentTab: number = 0;
  @State keyword: string = '';
  @State toastMsg: string = '';

  aboutToAppear(): void {
    this.loadRecords();
  }

  onPageShow(): void {
    this.loadRecords();
  }

  private async loadRecords(): Promise<void> {
    this.isLoading = true;
    try {
      if (this.currentTab === 4) {
        const result = await ApiService.getDeletedBorrows();
        if (result.code === 200) {
          this.allRecords = result.data;
          this.filterRecords();
        }
      } else {
        const status = this.currentTab === 1 ? 'borrowed' : this.currentTab === 2 ? 'returned' : this.currentTab === 3 ? 'overdue' : undefined;
        const result = await ApiService.getAllBorrows(status);
        if (result.code === 200) {
          this.allRecords = result.data;
          this.filterRecords();
        }
      }
    } catch (e) { /* ignore */ }
    this.isLoading = false;
  }

  private filterRecords(): void {
    if (!this.keyword) {
      this.records = this.allRecords;
      return;
    }
    const kw = this.keyword.toLowerCase();
    this.records = this.allRecords.filter((r: BorrowRecord) => {
      return (r.title && r.title.toLowerCase().indexOf(kw) >= 0) ||
        (r.user_name && r.user_name.toLowerCase().indexOf(kw) >= 0) ||
        (r.student_id && r.student_id.toLowerCase().indexOf(kw) >= 0);
    });
  }

  private onSearchChange(value: string): void {
    this.keyword = value;
    this.filterRecords();
  }

  private switchTab(index: number): void {
    this.currentTab = index;
    this.keyword = '';
    this.loadRecords();
  }

  // 管理员归还图书
  private async returnBook(record: BorrowRecord): Promise<void> {
    try {
      const result = await ApiService.returnBook(record.id);
      if (result.code === 200) {
        this.toastMsg = `已归还《${record.title}》`;
        this.loadRecords();
      } else {
        this.toastMsg = result.message || '归还失败';
      }
    } catch (e) {
      this.toastMsg = '网络错误';
    }
    setTimeout(() => { this.toastMsg = ''; }, 3000);
  }

  // 移入回收站
  private async deleteRecord(recordId: number): Promise<void> {
    try {
      const result = await ApiService.adminDeleteBorrowRecord(recordId);
      if (result.code === 200) {
        this.toastMsg = '已移入回收站';
        this.loadRecords();
      } else {
        this.toastMsg = result.message || '删除失败';
      }
    } catch (e) {
      this.toastMsg = '网络错误';
    }
    setTimeout(() => { this.toastMsg = ''; }, 3000);
  }

  // 从回收站恢复
  private async restoreRecord(recordId: number): Promise<void> {
    try {
      const result = await ApiService.adminRestoreBorrowRecord(recordId);
      if (result.code === 200) {
        this.toastMsg = '记录已恢复';
        this.loadRecords();
      } else {
        this.toastMsg = result.message || '恢复失败';
      }
    } catch (e) {
      this.toastMsg = '网络错误';
    }
    setTimeout(() => { this.toastMsg = ''; }, 3000);
  }

  private getStatusText(status: string): string {
    if (status === 'borrowed') return '借阅中';
    if (status === 'returned') return '已归还';
    if (status === 'overdue') return '已逾期';
    return status;
  }

  private getStatusColor(status: string): string {
    if (status === 'borrowed') return '#2196F3';
    if (status === 'returned') return '#4CAF50';
    if (status === 'overdue') return '#FF5252';
    return '#999999';
  }

  private formatDate(dateStr: string): string {
    if (!dateStr) return '-';
    const d = new Date(dateStr);
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
  }

  private getOverdueDays(dueDate: string): number {
    const now = new Date();
    const due = new Date(dueDate);
    return Math.max(0, Math.ceil((now.getTime() - due.getTime()) / (1000 * 60 * 60 * 24)));
  }

  build() {
    Stack() {
      Column() {
        Row() {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor(['#FFFFFF'])
            .onClick(() => router.back())
          Text('借阅管理').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').margin({ left: 8 })
          Blank()
          Text(`共${this.records.length}条`).fontSize(13).fontColor('#FFFFFFDD')
        }.width('100%').height(50).padding({ left: 16, right: 16 })
          .linearGradient({ direction: GradientDirection.Right, colors: [['#E65100', 0.0], ['#FF9800', 1.0]] })

        // 搜索栏
        Row() {
          TextInput({ placeholder: '搜索书名、借阅人、学号...', text: this.keyword })
            .layoutWeight(1).height(38).borderRadius(19).backgroundColor('#F5F5F5')
            .onChange((v: string) => { this.onSearchChange(v); })
        }.width('100%').padding({ left: 16, right: 16, top: 10, bottom: 4 })

        // 标签页（含回收站）
        Row() {
          this.TabItem('全部', 0)
          this.TabItem('借阅中', 1)
          this.TabItem('已归还', 2)
          this.TabItem('已逾期', 3)
          this.TabItem('回收站', 4)
        }.width('100%').height(45).backgroundColor('#FFFFFF')

        if (this.isLoading) {
          Column() { LoadingProgress().width(50).height(50) }.layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.records.length === 0) {
          Column() {
            Text(this.currentTab === 4 ? '🗑️' : '📋').fontSize(48)
            Text(this.keyword ? '没有匹配的记录' : (this.currentTab === 4 ? '回收站为空' : '暂无记录'))
              .fontSize(14).fontColor('#999999').margin({ top: 8 })
          }.layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          List({ space: 10 }) {
            ForEach(this.records, (record: BorrowRecord) => {
              ListItem() {
                Column() {
                  Row() {
                    Column() {
                      Text(record.title ? record.title.substring(0, 1) : '书')
                        .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
                    }.width(45).height(60).borderRadius(6)
                      .backgroundColor(this.currentTab === 4 ? '#9E9E9E' : (record.status === 'overdue' ? '#FF5252' : '#FF9800'))
                      .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)

                    Column() {
                      Text(record.title).fontSize(15).fontWeight(FontWeight.Bold).maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(`借阅人: ${record.user_name}(${record.student_id})`)
                        .fontSize(12).fontColor('#666666').margin({ top: 2 })
                      Row() {
                        Text(this.currentTab === 4 ? '已删除' : this.getStatusText(record.status)).fontSize(11).fontColor('#FFFFFF')
                          .backgroundColor(this.currentTab === 4 ? '#9E9E9E' : this.getStatusColor(record.status))
                          .borderRadius(4).padding({ left: 8, right: 8, top: 2, bottom: 2 })
                        if (record.status === 'overdue' && this.currentTab !== 4) {
                          Text(`逾期${this.getOverdueDays(record.due_date)}天`).fontSize(11).fontColor('#FF5252').margin({ left: 6 })
                        }
                      }.margin({ top: 4 })
                    }.layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: 10 })

                    // 操作按钮
                    if (this.currentTab === 4) {
                      // 回收站：恢复按钮
                      Button('恢复')
                        .fontSize(12).height(30).borderRadius(15)
                        .backgroundColor('#4CAF50')
                        .onClick(() => this.restoreRecord(record.id))
                    } else if (record.status === 'borrowed' || record.status === 'overdue') {
                      // 借阅中/已逾期：归还 + 删除
                      Column() {
                        Button('归还')
                          .fontSize(12).height(30).borderRadius(15)
                          .backgroundColor('#4CAF50')
                          .onClick(() => this.returnBook(record))
                        Button('删除')
                          .fontSize(12).height(30).borderRadius(15)
                          .backgroundColor('#9E9E9E')
                          .margin({ top: 4 })
                          .onClick(() => this.deleteRecord(record.id))
                      }
                    }
                  }

                  Row() {
                    Column() {
                      Text('借阅').fontSize(11).fontColor('#999999')
                      Text(this.formatDate(record.borrow_date)).fontSize(12).margin({ top: 2 })
                    }.layoutWeight(1).alignItems(HorizontalAlign.Center)
                    Column() {
                      Text('应还').fontSize(11).fontColor('#999999')
                      Text(this.formatDate(record.due_date)).fontSize(12).margin({ top: 2 })
                    }.layoutWeight(1).alignItems(HorizontalAlign.Center)
                    Column() {
                      Text('实还').fontSize(11).fontColor('#999999')
                      Text(record.return_date ? this.formatDate(record.return_date) : '-').fontSize(12).margin({ top: 2 })
                    }.layoutWeight(1).alignItems(HorizontalAlign.Center)
                  }.width('100%').margin({ top: 10 }).padding({ top: 10 }).borderWidth({ top: 0.5 }).borderColor('#EEEEEE')
                }.width('100%').padding(12).borderRadius(10).backgroundColor('#FFFFFF')
                  .shadow({ radius: 3, color: '#1A000000', offsetY: 1 })
              }
            })
          }.width('100%').layoutWeight(1).padding({ left: 16, right: 16, top: 12 })
        }

        this.AdminNavBar(2)
      }.width('100%').height('100%').backgroundColor('#F5F5F5')

      if (this.toastMsg) {
        Text(this.toastMsg)
          .fontSize(14).fontColor('#FFFFFF').padding({ left: 20, right: 20, top: 10, bottom: 10 })
          .borderRadius(20).backgroundColor('#33333399')
          .position({ x: '50%', y: '50%' })
          .translate({ x: '-50%', y: '-50%' })
      }
    }.width('100%').height('100%')
  }

  @Builder TabItem(title: string, index: number) {
    Column() {
      Text(title).fontSize(13)
        .fontColor(this.currentTab === index ? '#E65100' : '#666666')
        .fontWeight(this.currentTab === index ? FontWeight.Bold : FontWeight.Normal)
      Divider().strokeWidth(2).color(this.currentTab === index ? '#E65100' : 'transparent')
        .width('60%').margin({ top: 4 })
    }.layoutWeight(1).height('100%').justifyContent(FlexAlign.Center)
      .onClick(() => this.switchTab(index))
  }

  @Builder AdminNavBar(activeIndex: number) {
    Row() {
      this.NavItem('📊', '数据', 0, activeIndex === 0, () => router.pushUrl({ url: 'pages/AdminAnalytics' }))
      this.NavItem('📚', '图书', 1, activeIndex === 1, () => router.pushUrl({ url: 'pages/AdminBookManage' }))
      this.NavItem('📋', '借阅', 2, activeIndex === 2, () => {})
      this.NavItem('👥', '用户', 3, activeIndex === 3, () => router.pushUrl({ url: 'pages/AdminUserManage' }))
    }.width('100%').height(55).backgroundColor('#FFFFFF')
      .borderWidth({ top: 0.5 }).borderColor('#E0E0E0')
  }

  @Builder NavItem(emoji: string, label: string, index: number, isActive: boolean, action: () => void) {
    Column() {
      Text(emoji).fontSize(20)
      Text(label).fontSize(11).fontColor(isActive ? '#E65100' : '#999999')
        .fontWeight(isActive ? FontWeight.Bold : FontWeight.Normal)
    }.layoutWeight(1).height('100%').justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    .onClick(action)
  }
}
