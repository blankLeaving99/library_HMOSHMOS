import { router } from '@kit.ArkUI';
import { Book, BorrowRecord, SystemStats } from '../model/DataModel';
import { ApiService, getAuthToken } from '../service/ApiService';
import { http } from '@kit.NetworkKit';
import { fileIo as fs } from '@kit.CoreFileKit';

@Entry
@Component
struct AdminAnalytics {
  @State stats: SystemStats | null = null;
  @State lowStockBooks: Book[] = [];
  @State expiringBorrows: BorrowRecord[] = [];
  @State overdueBorrows: BorrowRecord[] = [];
  @State isLoading: boolean = true;
  @State currentTab: number = 0;
  @State showToast: boolean = false;
  @State toastMessage: string = '';

  aboutToAppear(): void {
    this.loadData();
  }

  onPageShow(): void {
    this.loadData();
  }

  private async loadData(): Promise<void> {
    this.isLoading = true;
    try {
      const statsResult = await ApiService.getSystemStats();
      if (statsResult.code === 200) {
        this.stats = statsResult.data;
      }

      const booksResult = await ApiService.getBooks(1, 100);
      if (booksResult.code === 200) {
        this.lowStockBooks = booksResult.data.list.filter((b: Book) => b.available_copies <= 2 && b.available_copies > 0);
      }

      await this.loadExpiringBorrows();
      await this.loadOverdueBorrows();
    } catch (e) {
      console.error('加载数据失败');
    }
    this.isLoading = false;
  }

  private async loadExpiringBorrows(): Promise<void> {
    try {
      const result = await ApiService.getAllBorrows('borrowed');
      if (result.code === 200) {
        const now = new Date();
        this.expiringBorrows = result.data.filter((r: BorrowRecord) => {
          const due = new Date(r.due_date);
          const days = Math.ceil((due.getTime() - now.getTime()) / (1000 * 60 * 60 * 24));
          return days >= 0 && days <= 3;
        });
      }
    } catch (e) { /* ignore */ }
  }

  private async loadOverdueBorrows(): Promise<void> {
    try {
      const result = await ApiService.getAllBorrows('overdue');
      if (result.code === 200) {
        this.overdueBorrows = result.data;
      }
    } catch (e) { /* ignore */ }
  }

  private getOverdueDays(dueDate: string): number {
    const now = new Date();
    const due = new Date(dueDate);
    return Math.max(0, Math.ceil((now.getTime() - due.getTime()) / (1000 * 60 * 60 * 24)));
  }

  private getEstimatedFine(record: BorrowRecord): number {
    const days = this.getOverdueDays(record.due_date);
    const rate = record.book_type === 'rare' ? 1.0 : 0.5;
    return days * rate;
  }

  private formatDate(dateStr: string): string {
    if (!dateStr) return '-';
    const d = new Date(dateStr);
    return `${d.getMonth() + 1}/${d.getDate()}`;
  }

  // 下载并保存CSV文件
  private async downloadAndSave(type: string, fileName: string): Promise<void> {
    const url = ApiService.getExportUrl(type);

    try {
      const httpRequest = http.createHttp();
      const token = getAuthToken();
      const headers: Record<string, string> = {};
      if (token) {
        headers['Authorization'] = `Bearer ${token}`;
      }
      const response = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        header: headers,
        connectTimeout: 10000,
        readTimeout: 10000
      });

      if (response.responseCode === 200) {
        const csvData = response.result as string;

        // 获取应用文档目录
        const ctx = getContext(this);
        const docsDir = ctx.filesDir;
        const filePath = `${docsDir}/${fileName}`;

        // 写入文件
        const file = fs.openSync(filePath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
        fs.writeSync(file.fd, csvData);
        fs.closeSync(file);

        this.toastMessage = `✅ 文件已保存！\n路径: ${filePath}`;
        this.showToastToast();
      } else {
        this.toastMessage = '下载失败';
        this.showToastToast();
      }
      httpRequest.destroy();
    } catch (e) {
      this.toastMessage = `下载失败: ${e.message}`;
      this.showToastToast();
    }
  }

  private showToastToast(): void {
    this.showToast = true;
    setTimeout(() => {
      this.showToast = false;
    }, 3000);
  }

  build() {
    Stack() {
      Column() {
        // 顶部
        Row() {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor(['#FFFFFF'])
            .onClick(() => router.back())
          Text('数据分析').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').margin({ left: 8 })
          Blank()
        }.width('100%').height(50).padding({ left: 16, right: 16 })
          .linearGradient({ direction: GradientDirection.Right, colors: [['#1565C0', 0.0], ['#1976D2', 1.0]] })

        // 标签页
        Row() {
          this.TabItem('概览', 0)
          this.TabItem('库存预警', 1)
          this.TabItem('到期提醒', 2)
          this.TabItem('逾期统计', 3)
        }.width('100%').height(45).backgroundColor('#FFFFFF')

        if (this.isLoading) {
          Column() { LoadingProgress().width(50).height(50) }.layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column() {
              if (this.currentTab === 0) { this.OverviewTab() }
              if (this.currentTab === 1) { this.LowStockTab() }
              if (this.currentTab === 2) { this.ExpiringTab() }
              if (this.currentTab === 3) { this.OverdueTab() }
            }.width('100%').padding(16)
          }.layoutWeight(1)
        }

        // 底部导航栏
        this.AdminNavBar(0)
      }.width('100%').height('100%').backgroundColor('#F5F5F5')

      // Toast 提示
      if (this.showToast) {
        Column() {
          Text(this.toastMessage)
            .fontSize(14).fontColor('#FFFFFF')
            .padding({ left: 20, right: 20, top: 10, bottom: 10 })
            .borderRadius(20)
            .backgroundColor('#33333399')
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .onClick(() => { this.showToast = false; })
      }
    }.width('100%').height('100%')
  }

  @Builder TabItem(title: string, index: number) {
    Column() {
      Text(title)
        .fontSize(14)
        .fontColor(this.currentTab === index ? '#1976D2' : '#666666')
        .fontWeight(this.currentTab === index ? FontWeight.Bold : FontWeight.Normal)
      Divider()
        .strokeWidth(2)
        .color(this.currentTab === index ? '#1976D2' : 'transparent')
        .width('60%')
        .margin({ top: 4 })
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.currentTab = index; })
  }

  @Builder OverviewTab() {
    Column() {
      // 统计卡片
      Row() {
        this.StatCard('📚', '图书总数', this.stats?.totalBooks?.toString() || '0', '#1565C0')
        this.StatCard('👥', '用户总数', this.stats?.totalUsers?.toString() || '0', '#2E7D32')
      }.width('100%')

      Row() {
        this.StatCard('📖', '借阅中', this.stats?.borrowedCount?.toString() || '0', '#E65100')
        this.StatCard('⏰', '已逾期', this.stats?.overdueCount?.toString() || '0', '#C62828')
      }.width('100%')

      Row() {
        this.StatCard('✅', '已归还', this.stats?.returnedCount?.toString() || '0', '#2E7D32')
        this.StatCard('⚠️', '库存预警', this.lowStockBooks.length.toString() || '0', '#FF9800')
      }.width('100%')

      // 快捷操作
      Text('快捷操作')
        .fontSize(16).fontWeight(FontWeight.Bold)
        .width('100%').margin({ top: 20, bottom: 12 })

      Row() {
        Button('库存预警')
          .layoutWeight(1).height(40).fontSize(13)
          .backgroundColor('#FF9800')
          .onClick(() => { this.currentTab = 1; })
        Button('到期提醒')
          .layoutWeight(1).height(40).fontSize(13).margin({ left: 8 })
          .backgroundColor('#2196F3')
          .onClick(() => { this.currentTab = 2; })
      }.width('100%')

      Row() {
        Button('逾期统计')
          .layoutWeight(1).height(40).fontSize(13)
          .backgroundColor('#F44336')
          .onClick(() => { this.currentTab = 3; })
        Button('用户管理')
          .layoutWeight(1).height(40).fontSize(13).margin({ left: 8 })
          .backgroundColor('#4CAF50')
          .onClick(() => { router.pushUrl({ url: 'pages/AdminUserManage' }); })
      }.width('100%').margin({ top: 8 })

      // 数据导出
      Text('数据导出')
        .fontSize(16).fontWeight(FontWeight.Bold)
        .width('100%').margin({ top: 20, bottom: 12 })

      Column() {
        Row() {
          Text('📚 图书数据').fontSize(14).fontColor('#333333').layoutWeight(1)
          Button('下载CSV')
            .fontSize(12).height(32).width(80)
            .backgroundColor('#4CAF50')
            .onClick(() => this.downloadAndSave('books', '图书数据.csv'))
        }.width('100%').padding({ top: 8, bottom: 8 })

        Divider().color('#F0F0F0')

        Row() {
          Text('📋 借阅记录').fontSize(14).fontColor('#333333').layoutWeight(1)
          Button('下载CSV')
            .fontSize(12).height(32).width(80)
            .backgroundColor('#2196F3')
            .onClick(() => this.downloadAndSave('borrows', '借阅记录.csv'))
        }.width('100%').padding({ top: 8, bottom: 8 })

        Divider().color('#F0F0F0')

        Row() {
          Text('👥 用户数据').fontSize(14).fontColor('#333333').layoutWeight(1)
          Button('下载CSV')
            .fontSize(12).height(32).width(80)
            .backgroundColor('#9C27B0')
            .onClick(() => this.downloadAndSave('users', '用户数据.csv'))
        }.width('100%').padding({ top: 8, bottom: 8 })
      }.width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(12)
        .shadow({ radius: 4, color: '#1A000000', offsetY: 2 })
    }
  }

  @Builder LowStockTab() {
    Column() {
      Row() {
        Text('⚠️ 库存不足图书').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#FF9800')
        Blank()
        Text(`共${this.lowStockBooks.length}本`).fontSize(12).fontColor('#999999')
      }.width('100%').margin({ bottom: 12 })

      if (this.lowStockBooks.length === 0) {
        Column() {
          Text('✅').fontSize(48)
          Text('库存充足，无需预警').fontSize(14).fontColor('#999999').margin({ top: 8 })
        }.width('100%').padding(40).alignItems(HorizontalAlign.Center)
      } else {
        ForEach(this.lowStockBooks, (book: Book) => {
          Row() {
            Column() {
              Text(book.title).fontSize(14).fontWeight(FontWeight.Bold).maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(book.author).fontSize(12).fontColor('#666666').margin({ top: 2 })
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)

            Column() {
              Text(`仅剩 ${book.available_copies} 本`)
                .fontSize(13).fontColor('#FF5252').fontWeight(FontWeight.Bold)
              Text(`总${book.total_copies}本`).fontSize(11).fontColor('#999999')
            }
          }.width('100%').padding(12).backgroundColor('#FFFFFF').borderRadius(8)
            .margin({ bottom: 8 }).shadow({ radius: 2, color: '#1A000000', offsetY: 1 })
        })
      }
    }
  }

  @Builder ExpiringTab() {
    Column() {
      Row() {
        Text('⏰ 即将到期借阅').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#2196F3')
        Blank()
        Text(`共${this.expiringBorrows.length}条`).fontSize(12).fontColor('#999999')
      }.width('100%').margin({ bottom: 12 })

      if (this.expiringBorrows.length === 0) {
        Column() {
          Text('✅').fontSize(48)
          Text('暂无即将到期的借阅').fontSize(14).fontColor('#999999').margin({ top: 8 })
        }.width('100%').padding(40).alignItems(HorizontalAlign.Center)
      } else {
        ForEach(this.expiringBorrows, (record: BorrowRecord) => {
          Row() {
            Column() {
              Text(record.title || '').fontSize(14).fontWeight(FontWeight.Bold).maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(`用户: ${record.user_name || ''} (${record.student_id || ''})`)
                .fontSize(12).fontColor('#666666').margin({ top: 2 })
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)

            Column() {
              Text(`到期: ${this.formatDate(record.due_date)}`)
                .fontSize(12).fontColor('#FF9800')
            }
          }.width('100%').padding(12).backgroundColor('#FFFFFF').borderRadius(8)
            .margin({ bottom: 8 }).shadow({ radius: 2, color: '#1A000000', offsetY: 1 })
        })
      }
    }
  }

  @Builder OverdueTab() {
    Column() {
      Row() {
        Text('🔴 逾期借阅').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#F44336')
        Blank()
        Text(`共${this.overdueBorrows.length}条`).fontSize(12).fontColor('#999999')
      }.width('100%').margin({ bottom: 12 })

      if (this.overdueBorrows.length > 0) {
        Row() {
          Text('预估总罚金:').fontSize(14).fontColor('#333333')
          Text(`¥${this.overdueBorrows.reduce((sum, r) => sum + this.getEstimatedFine(r), 0).toFixed(2)}`)
            .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#F44336').margin({ left: 8 })
        }.width('100%').padding(16).backgroundColor('#FFF3F3').borderRadius(8).margin({ bottom: 12 })
      }

      if (this.overdueBorrows.length === 0) {
        Column() {
          Text('✅').fontSize(48)
          Text('暂无逾期借阅').fontSize(14).fontColor('#999999').margin({ top: 8 })
        }.width('100%').padding(40).alignItems(HorizontalAlign.Center)
      } else {
        ForEach(this.overdueBorrows, (record: BorrowRecord) => {
          Row() {
            Column() {
              Text(record.title || '').fontSize(14).fontWeight(FontWeight.Bold).maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(`用户: ${record.user_name || ''} (${record.student_id || ''})`)
                .fontSize(12).fontColor('#666666').margin({ top: 2 })
              Text(`应还: ${this.formatDate(record.due_date)}`).fontSize(11).fontColor('#999999').margin({ top: 2 })
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)

            Column() {
              Text(`逾期${this.getOverdueDays(record.due_date)}天`)
                .fontSize(12).fontColor('#F44336')
              Text(`罚金 ¥${this.getEstimatedFine(record).toFixed(2)}`)
                .fontSize(13).fontWeight(FontWeight.Bold).fontColor('#F44336').margin({ top: 2 })
            }
          }.width('100%').padding(12).backgroundColor('#FFFFFF').borderRadius(8)
            .margin({ bottom: 8 }).shadow({ radius: 2, color: '#1A000000', offsetY: 1 })
        })
      }
    }
  }

  // 管理员底部导航栏
  @Builder AdminNavBar(activeIndex: number) {
    Row() {
      this.NavItem('📊', '数据', 0, activeIndex === 0, () => {})
      this.NavItem('📚', '图书', 1, activeIndex === 1, () => router.pushUrl({ url: 'pages/AdminBookManage' }))
      this.NavItem('📋', '借阅', 2, activeIndex === 2, () => router.pushUrl({ url: 'pages/AdminBorrowManage' }))
      this.NavItem('👥', '用户', 3, activeIndex === 3, () => router.pushUrl({ url: 'pages/AdminUserManage' }))
    }.width('100%').height(55).backgroundColor('#FFFFFF')
      .borderWidth({ top: 0.5 }).borderColor('#E0E0E0')
  }

  @Builder NavItem(emoji: string, label: string, index: number, isActive: boolean, action: () => void) {
    Column() {
      Text(emoji).fontSize(20)
      Text(label).fontSize(11).fontColor(isActive ? '#1565C0' : '#999999')
        .fontWeight(isActive ? FontWeight.Bold : FontWeight.Normal)
    }.layoutWeight(1).height('100%').justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    .onClick(action)
  }

  @Builder StatCard(emoji: string, label: string, value: string, color: string) {
    Column() {
      Text(emoji).fontSize(24)
      Text(value).fontSize(24).fontWeight(FontWeight.Bold).fontColor(color).margin({ top: 4 })
      Text(label).fontSize(12).fontColor('#666666').margin({ top: 2 })
    }
    .layoutWeight(1)
    .padding(12)
    .margin(4)
    .borderRadius(12)
    .backgroundColor('#FFFFFF')
    .alignItems(HorizontalAlign.Center)
    .shadow({ radius: 4, color: '#1A000000', offsetY: 2 })
  }
}
