import { router } from '@kit.ArkUI';
import { BorrowRecord, UserInfo } from '../model/DataModel';
import { ApiService } from '../service/ApiService';

@Entry
@Component
struct MyBorrow {
  @State records: BorrowRecord[] = [];
  @State isLoading: boolean = true;
  @State currentUser: UserInfo | null = null;
  @State currentTab: number = 0; // 0=全部, 1=借阅中, 2=已归还, 3=已逾期
  @State returnMessage: string = '';
  @State showReturnResult: boolean = false;
  @State returnSuccess: boolean = false;
  @State totalFine: number = 0;

  aboutToAppear(): void {
    const saved = AppStorage.get<string>('currentUser');
    if (saved) {
      this.currentUser = JSON.parse(saved) as UserInfo;
      this.loadRecords();
      this.loadFineSummary();
    } else {
      this.isLoading = false;
    }
  }

  onPageShow(): void {
    this.loadRecords();
    this.loadFineSummary();
  }

  private async loadRecords(status?: string): Promise<void> {
    if (!this.currentUser) return;
    this.isLoading = true;
    try {
      const result = await ApiService.getBorrowRecords(this.currentUser.id, status);
      if (result.code === 200) {
        this.records = result.data;
      }
    } catch (e) {
      console.error('加载借阅记录失败');
    }
    this.isLoading = false;
  }

  private async loadFineSummary(): Promise<void> {
    if (!this.currentUser) return;
    try {
      const result = await ApiService.getFineSummary(this.currentUser.id);
      if (result.code === 200) {
        this.totalFine = result.data.total_paid + result.data.estimated_current;
      }
    } catch (e) { /* ignore */ }
  }

  private switchTab(index: number): void {
    this.currentTab = index;
    if (index === 0) this.loadRecords();
    else if (index === 1) this.loadRecords('borrowed');
    else if (index === 2) this.loadRecords('returned');
    else this.loadRecords('overdue');
  }

  private async doReturn(recordId: number): Promise<void> {
    try {
      const result = await ApiService.returnBook(recordId);
      if (result.code === 200) {
        this.returnMessage = result.message || '归还成功！';
        this.returnSuccess = true;
        this.loadRecords();
        this.loadFineSummary();
        // 刷新 AppStorage 中的用户信息
        if (this.currentUser) {
          AppStorage.setOrCreate<string>('currentUser', JSON.stringify(this.currentUser));
        }
      } else {
        this.returnMessage = result.message || '归还失败';
        this.returnSuccess = false;
      }
    } catch (e) {
      this.returnMessage = '网络错误，请重试';
      this.returnSuccess = false;
    }
    this.showReturnResult = true;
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

  private getDaysRemainingText(record: BorrowRecord): string {
    if (record.status === 'returned') return '';
    const days = record.days_remaining;
    if (days < 0) return `逾期${Math.abs(days)}天`;
    if (days === 0) return '今天到期';
    if (days <= 3) return `还剩${days}天`;
    return `还剩${days}天`;
  }

  private getDaysRemainingColor(record: BorrowRecord): string {
    if (record.status === 'returned') return '#999999';
    const days = record.days_remaining;
    if (days < 0) return '#FF5252';
    if (days <= 3) return '#FF9800';
    return '#4CAF50';
  }

  private getEstimatedFine(record: BorrowRecord): string {
    if (record.status === 'returned' && record.fine > 0) return `罚金 ¥${record.fine.toFixed(2)}`;
    if (record.status !== 'overdue' && record.days_remaining >= 0) return '';
    const days = Math.max(0, Math.abs(record.days_remaining));
    const rate = record.book_type === 'rare' ? 1.0 : 0.5;
    const fine = days * rate;
    return fine > 0 ? `预估罚金 ¥${fine.toFixed(2)}` : '';
  }

  build() {
    Stack() {
      Column() {
        // 顶部导航栏
        Row() {
          SymbolGlyph($r('sys.symbol.chevron_left'))
            .fontSize(24)
            .fontColor(['#333333'])
            .onClick(() => router.back())
          Text('借阅记录')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .margin({ left: 8 })
          Blank()
          if (this.currentUser) {
            Text(this.currentUser.is_vip ? 'VIP' : '普通')
              .fontSize(12)
              .fontColor('#FFFFFF')
              .backgroundColor(this.currentUser.is_vip ? '#FF9800' : '#999999')
              .borderRadius(10)
              .padding({ left: 8, right: 8, top: 2, bottom: 2 })
          }
        }
        .width('100%')
        .height(50)
        .padding({ left: 16, right: 16 })
        .backgroundColor('#FFFFFF')

        if (!this.currentUser) {
          Column() {
            Text('请先登录查看借阅记录')
              .fontSize(16)
              .fontColor('#999999')
            Button('去登录')
              .width(120)
              .height(36)
              .margin({ top: 12 })
              .onClick(() => router.back())
          }
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          // 罚金提示（如果有逾期）
          if (this.totalFine > 0) {
            Row() {
              Text('⚠️').fontSize(16)
              Text(`当前有逾期罚金：¥${this.totalFine.toFixed(2)}`)
                .fontSize(14).fontColor('#FF5252').margin({ left: 8 })
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .backgroundColor('#FFF3F3')
          }

          // 标签页
          Row() {
            this.TabItem('全部', 0)
            this.TabItem('借阅中', 1)
            this.TabItem('已归还', 2)
            this.TabItem('已逾期', 3)
          }
          .width('100%')
          .height(45)
          .backgroundColor('#FFFFFF')

          if (this.isLoading) {
            Column() {
              LoadingProgress().width(50).height(50)
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
          } else if (this.records.length === 0) {
            Column() {
              Text('📚').fontSize(48)
              Text('暂无借阅记录').fontSize(16).fontColor('#999999').margin({ top: 12 })
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
          } else {
            List({ space: 12 }) {
              ForEach(this.records, (record: BorrowRecord) => {
                ListItem() {
                  this.RecordCard(record)
                }
              })
            }
            .width('100%')
            .layoutWeight(1)
            .padding({ left: 16, right: 16, top: 12 })
          }
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F5F5F5')

      // 归还结果弹窗
      if (this.showReturnResult) {
        Column() {
          Column() {
            SymbolGlyph(this.returnSuccess ? $r('sys.symbol.checkmark_circle') : $r('sys.symbol.xmark_circle'))
              .fontSize(48)
              .fontColor([this.returnSuccess ? '#4CAF50' : '#FF5252'])
            Text(this.returnMessage)
              .fontSize(16)
              .margin({ top: 12 })
              .textAlign(TextAlign.Center)
            Button('确定')
              .width(120)
              .height(36)
              .margin({ top: 20 })
              .onClick(() => { this.showReturnResult = false; })
          }
          .width(280)
          .padding(24)
          .borderRadius(16)
          .backgroundColor('#FFFFFF')
          .alignItems(HorizontalAlign.Center)
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .justifyContent(FlexAlign.Center)
        .onClick(() => { this.showReturnResult = false; })
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder TabItem(title: string, index: number) {
    Column() {
      Text(title)
        .fontSize(15)
        .fontColor(this.currentTab === index ? '#2196F3' : '#666666')
        .fontWeight(this.currentTab === index ? FontWeight.Bold : FontWeight.Normal)
      Divider()
        .strokeWidth(2)
        .color(this.currentTab === index ? '#2196F3' : 'transparent')
        .width('60%')
        .margin({ top: 6 })
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .onClick(() => this.switchTab(index))
  }

  @Builder RecordCard(record: BorrowRecord) {
    Column() {
      Row() {
        // 封面占位
        Column() {
          Text(record.title ? record.title.substring(0, 1) : '书')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
        }
        .width(50)
        .height(65)
        .borderRadius(6)
        .backgroundColor(record.book_type === 'rare' ? '#FF9800' : '#2196F3')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)

        Column() {
          Row() {
            Text(record.title)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor('#333333')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
            if (record.book_type === 'rare') {
              Text('典藏')
                .fontSize(10)
                .fontColor('#FFFFFF')
                .backgroundColor('#FF9800')
                .borderRadius(4)
                .padding({ left: 4, right: 4, top: 1, bottom: 1 })
            }
          }.width('100%')

          Text(record.author)
            .fontSize(13)
            .fontColor('#666666')
            .margin({ top: 4 })

          Row() {
            Text(this.getStatusText(record.status))
              .fontSize(12)
              .fontColor('#FFFFFF')
              .backgroundColor(this.getStatusColor(record.status))
              .borderRadius(4)
              .padding({ left: 8, right: 8, top: 2, bottom: 2 })

            // 剩余天数/逾期天数
            if (record.status !== 'returned') {
              Text(this.getDaysRemainingText(record))
                .fontSize(12)
                .fontColor(this.getDaysRemainingColor(record))
                .margin({ left: 8 })
            }

            Blank()

            // 罚金信息
            Text(this.getEstimatedFine(record))
              .fontSize(11)
              .fontColor('#FF5252')
          }
          .width('100%')
          .margin({ top: 6 })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 12 })
      }

      // 日期信息
      Row() {
        Column() {
          Text('借阅日期')
            .fontSize(11)
            .fontColor('#999999')
          Text(this.formatDate(record.borrow_date))
            .fontSize(13)
            .fontColor('#333333')
            .margin({ top: 2 })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Center)

        Column() {
          Text('应还日期')
            .fontSize(11)
            .fontColor('#999999')
          Text(this.formatDate(record.due_date))
            .fontSize(13)
            .fontColor(record.status === 'overdue' ? '#FF5252' : '#333333')
            .margin({ top: 2 })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Center)

        Column() {
          Text('归还日期')
            .fontSize(11)
            .fontColor('#999999')
          Text(record.return_date ? this.formatDate(record.return_date) : '-')
            .fontSize(13)
            .fontColor('#333333')
            .margin({ top: 2 })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .margin({ top: 12 })
      .padding({ top: 12 })
      .borderWidth({ top: 0.5 })
      .borderColor('#EEEEEE')

      // 归还按钮
      if (record.status === 'borrowed' || record.status === 'overdue') {
        Button('归还图书')
          .width('100%')
          .height(36)
          .margin({ top: 12 })
          .fontSize(14)
          .backgroundColor(record.status === 'overdue' ? '#FF5252' : '#4CAF50')
          .onClick(() => this.doReturn(record.id))
      }
    }
    .width('100%')
    .padding(12)
    .borderRadius(12)
    .backgroundColor('#FFFFFF')
    .shadow({ radius: 4, color: '#1A000000', offsetY: 2 })
  }
}
