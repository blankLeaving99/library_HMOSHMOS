import { router } from '@kit.ArkUI';
import { Book, BorrowRecord, Category, UserInfo } from '../model/DataModel';
import { ApiService, setAuthToken, clearAuthToken } from '../service/ApiService';

@Entry
@Component
struct Index {
  @State currentIndex: number = 0;
  @State currentUser: UserInfo | null = null;
  @State isLoggedIn: boolean = false;
  @State showLogin: boolean = false;
  @State studentIdInput: string = '';
  @State passwordInput: string = '';
  @State loginError: string = '';
  @State refreshTrigger: number = 0;
  @State reminders: BorrowRecord[] = [];
  @State rainbowColor: string = '#FF4081';
  private gradientTimer: number = -1;
  private currentHue: number = 0;
  @State hotBooks: Book[] = [];

  aboutToAppear(): void {
    this.loadUser();
    this.loadHotBooks();
    // 启动五彩渐变动画
    this.gradientTimer = setInterval(() => {
      this.currentHue = (this.currentHue + 3) % 360;
      animateTo({ duration: 100, curve: Curve.Linear }, () => {
        this.rainbowColor = this.hueToRgb(this.currentHue);
      });
    }, 100) as number;
  }

  aboutToDisappear(): void {
    if (this.gradientTimer >= 0) {
      clearInterval(this.gradientTimer);
    }
  }

  onPageShow(): void {
    this.loadUser();
    this.refreshTrigger++;
  }

  private loadUser(): void {
    const saved = AppStorage.get<string>('currentUser');
    if (saved) {
      try {
        this.currentUser = JSON.parse(saved) as UserInfo;
        this.isLoggedIn = true;
        // 恢复 JWT Token
        const savedToken = AppStorage.get<string>('authToken');
        if (savedToken) {
          setAuthToken(savedToken);
        }
        this.loadReminders();
      } catch (e) {
        // ignore
      }
    } else {
      this.reminders = [];
    }
  }

  private async loadHotBooks(): Promise<void> {
    try {
      const result = await ApiService.getBooks(1, 6);
      if (result.code === 200) {
        this.hotBooks = result.data.list;
      }
    } catch (e) { /* ignore */ }
  }

  private async loadReminders(): Promise<void> {
    if (!this.currentUser) return;
    try {
      const result = await ApiService.getBorrowReminders(this.currentUser.id);
      if (result.code === 200) {
        this.reminders = result.data;
      }
    } catch (e) { /* ignore */ }
  }

  private async doLogin(): Promise<void> {
    if (!this.studentIdInput || !this.passwordInput) {
      this.loginError = '请输入学号和密码';
      return;
    }
    try {
      const result = await ApiService.login(this.studentIdInput, this.passwordInput);
      if (result.code === 200) {
        this.currentUser = result.data;
        this.isLoggedIn = true;
        this.showLogin = false;
        this.loginError = '';
        AppStorage.setOrCreate<string>('currentUser', JSON.stringify(result.data));
        // 保存 JWT Token
        if (result.token) {
          AppStorage.setOrCreate<string>('authToken', result.token);
        }

        // 登录后立即加载提醒和推荐
        this.loadReminders();

        // 角色分流：管理员跳转管理后台
        if (result.data.role === 'admin') {
          router.pushUrl({ url: 'pages/AdminDashboard' });
        }
      } else {
        this.loginError = result.message || '登录失败';
      }
    } catch (e) {
      this.loginError = '网络错误: ' + JSON.stringify(e).substring(0, 100);
    }
  }

  private logout(): void {
    this.currentUser = null;
    this.isLoggedIn = false;
    AppStorage.delete('currentUser');
    AppStorage.delete('authToken');
    clearAuthToken();
  }

  build() {
    Stack() {
      // 管理员：5个Tab（首页/图书/管理后台/推荐/我的）
      if (this.isLoggedIn && this.currentUser && this.currentUser.role === 'admin') {
        Tabs({ barPosition: BarPosition.End, index: this.currentIndex }) {
          TabContent() {
            Column() { this.HomeHeader(); this.HomeContent() }.width('100%').height('100%').backgroundColor('#F5F5F5')
          }.tabBar(this.TabItem('首页', $r('sys.symbol.house'), 0))

          TabContent() {
            BookListPage({ refreshTrigger: this.refreshTrigger })
          }.tabBar(this.TabItem('图书', $r('sys.symbol.book'), 1))

          TabContent() {
            Column() {}.width('100%').height('100%').backgroundColor('#F5F5F5')
          }.tabBar(this.AdminTabItem())

          TabContent() {
            BookRecommendPage({ refreshTrigger: this.refreshTrigger })
          }.tabBar(this.TabItem('推荐', $r('sys.symbol.star'), 3))

          TabContent() {
            Column() { this.ProfileHeader(); this.ProfileContent() }.width('100%').height('100%').backgroundColor('#F5F5F5')
          }.tabBar(this.TabItem('我的', $r('sys.symbol.person'), 4))
        }
        .onChange((index: number) => {
          if (index === 2) {
            router.pushUrl({ url: 'pages/AdminDashboard' });
          } else {
            this.currentIndex = index;
          }
        })
        .width('100%').height('100%')
      } else {
        // 普通用户：4个Tab（首页/图书/推荐/我的）
        Tabs({ barPosition: BarPosition.End, index: this.currentIndex }) {
          TabContent() {
            Column() { this.HomeHeader(); this.HomeContent() }.width('100%').height('100%').backgroundColor('#F5F5F5')
          }.tabBar(this.TabItem('首页', $r('sys.symbol.house'), 0))

          TabContent() {
            BookListPage({ refreshTrigger: this.refreshTrigger })
          }.tabBar(this.TabItem('图书', $r('sys.symbol.book'), 1))

          TabContent() {
            BookRecommendPage({ refreshTrigger: this.refreshTrigger })
          }.tabBar(this.TabItem('推荐', $r('sys.symbol.star'), 2))

          TabContent() {
            Column() { this.ProfileHeader(); this.ProfileContent() }.width('100%').height('100%').backgroundColor('#F5F5F5')
          }.tabBar(this.TabItem('我的', $r('sys.symbol.person'), 3))
        }
        .onChange((index: number) => { this.currentIndex = index; })
        .width('100%').height('100%')
      }

      // 登录弹窗
      if (this.showLogin) {
        Column() {
          Column() {
            Text('用户登录')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .margin({ bottom: 20 })

            TextInput({ placeholder: '请输入学号', text: this.studentIdInput })
              .width('100%')
              .height(44)
              .margin({ bottom: 12 })
              .onChange((value: string) => { this.studentIdInput = value; })

            TextInput({ placeholder: '请输入密码', text: this.passwordInput })
              .width('100%')
              .height(44)
              .type(InputType.Password)
              .margin({ bottom: 12 })
              .onChange((value: string) => { this.passwordInput = value; })

            if (this.loginError) {
              Text(this.loginError)
                .fontSize(13)
                .fontColor('#FF5252')
                .margin({ bottom: 8 })
            }

            Row() {
              Button('取消')
                .layoutWeight(1)
                .height(40)
                .backgroundColor('#EEEEEE')
                .fontColor('#666666')
                .onClick(() => {
                  this.showLogin = false;
                  this.loginError = '';
                })
              Button('登录')
                .layoutWeight(1)
                .height(40)
                .margin({ left: 12 })
                .onClick(() => { this.doLogin(); })
            }
            .width('100%')


            Row() {
              Text('没有账号？').fontSize(13).fontColor('#666666')
              Text('去注册').fontSize(13).fontColor('#2196F3')
                .onClick(() => {
                  this.showLogin = false;
                  router.pushUrl({ url: 'pages/Register' });
                })
            }.margin({ top: 8 })

            Text('忘记密码?').fontSize(13).fontColor('#FF9800').margin({ top: 8 })
              .onClick(() => {
                this.showLogin = false;
                router.pushUrl({ url: 'pages/ForgotPassword' });
              })
          }
          .width(300)
          .padding(24)
          .borderRadius(16)
          .backgroundColor('#FFFFFF')
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .justifyContent(FlexAlign.Center)
        .onClick(() => { this.showLogin = false; })
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder TabItem(title: string, icon: Resource, index: number) {
    Column() {
      SymbolGlyph(icon)
        .fontSize(24)
        .fontColor([this.currentIndex === index ? '#2196F3' : '#999999'])
      Text(title)
        .fontSize(12)
        .fontColor(this.currentIndex === index ? '#2196F3' : '#999999')
        .margin({ top: 4 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  // 管理员中心凸起按钮（五彩动态渐变）
  @Builder AdminTabItem() {
    Column() {
      Column() {
        Text('⚙').fontSize(22).fontColor('#FFFFFF')
      }
      .width(40).height(40)
      .borderRadius(20)
      .backgroundColor(this.rainbowColor)
      .shadow({ radius: 6, color: '#66FF4081', offsetY: 2 })
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .margin({ top: -6 })
      .onClick(() => { router.pushUrl({ url: 'pages/AdminDashboard' }); })
      Text('管理').fontSize(11).fontColor('#FF4081').fontWeight(FontWeight.Bold).margin({ top: 1 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  // HSV转RGB（饱和度100%，亮度100%）
  private hueToRgb(h: number): string {
    const s = 1.0;
    const v = 1.0;
    const c = v * s;
    const x = c * (1 - Math.abs((h / 60) % 2 - 1));
    const m = v - c;
    let r = 0, g = 0, b = 0;
    if (h < 60) { r = c; g = x; }
    else if (h < 120) { r = x; g = c; }
    else if (h < 180) { g = c; b = x; }
    else if (h < 240) { g = x; b = c; }
    else if (h < 300) { r = x; b = c; }
    else { r = c; b = x; }
    const ri = Math.round((r + m) * 255);
    const gi = Math.round((g + m) * 255);
    const bi = Math.round((b + m) * 255);
    return `rgb(${ri},${gi},${bi})`;
  }

  // 首页头部
  @Builder HomeHeader() {
    Row() {
      Column() {
        Text('图书馆')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
        Text('在线图书馆管理系统')
          .fontSize(14)
          .fontColor('#FFFFFFCC')
          .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)

      Blank()
      if (this.isLoggedIn && this.currentUser) {
        Row() {
          Text(`你好, ${this.currentUser.name}`)
            .fontSize(14)
            .fontColor('#FFFFFF')
          if (this.currentUser.is_vip) {
            Text('VIP')
              .fontSize(10)
              .fontColor('#FFFFFF')
              .backgroundColor('#FF9800')
              .borderRadius(8)
              .padding({ left: 6, right: 6, top: 1, bottom: 1 })
              .margin({ left: 6 })
          }
          if (this.currentUser.role === 'admin') {
            Text('管理后台')
              .fontSize(12)
              .fontColor('#FFFFFF')
              .backgroundColor('#E65100')
              .borderRadius(8)
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              .margin({ left: 8 })
              .onClick(() => { router.pushUrl({ url: 'pages/AdminDashboard' }); })
          }
        }
      }
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 40, bottom: 20 })
    .linearGradient({
      direction: GradientDirection.Right,
      colors: [['#1976D2', 0.0], ['#2196F3', 1.0]]
    })
  }

  // 首页内容
  @Builder HomeContent() {
    Column() {
      // 快捷入口
      Row() {
        this.QuickEntry('图书查询', $r('sys.symbol.magnifyingglass'), '#4CAF50', () => {
          this.currentIndex = 1;
        })
        this.QuickEntry('借阅记录', $r('sys.symbol.doc'), '#FF9800', () => {
          if (this.isLoggedIn) {
            router.pushUrl({ url: 'pages/MyBorrow' });
          } else {
            this.showLogin = true;
          }
        })
        this.QuickEntry('图书推荐', $r('sys.symbol.star'), '#E91E63', () => {
          this.currentIndex = 2;
        })
        if (this.isLoggedIn && this.currentUser && this.currentUser.role === 'admin') {
          this.QuickEntry('管理后台', $r('sys.symbol.book'), '#E65100', () => {
            router.pushUrl({ url: 'pages/AdminDashboard' });
          })
        } else {
          this.QuickEntry('个人中心', $r('sys.symbol.person'), '#9C27B0', () => {
            this.currentIndex = 3;
          })
        }
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceAround)
      .padding(20)

      // 到期提醒卡片
      if (this.isLoggedIn && this.reminders.length > 0) {
        Column() {
          Row() {
            Text('⏰').fontSize(16)
            Text('借阅到期提醒').fontSize(15).fontWeight(FontWeight.Bold).fontColor('#FF9800').margin({ left: 8 })
            Blank()
            Text('查看全部').fontSize(12).fontColor('#2196F3')
              .onClick(() => router.pushUrl({ url: 'pages/MyBorrow' }))
          }.width('100%')

          ForEach(this.reminders, (record: BorrowRecord) => {
            Row() {
              // 图标
              Column() {
                Text(record.book_type === 'rare' ? '🏛️' : '📖').fontSize(16)
              }.width(32).height(32).borderRadius(16)
                .backgroundColor(record.days_remaining === 0 ? '#FFEBEE' : '#FFF3E0')
                .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)

              // 图书信息
              Column() {
                Text(record.title).fontSize(14).fontWeight(FontWeight.Bold).fontColor('#333333')
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Row() {
                  if (record.book_type === 'rare') {
                    Text('典藏').fontSize(10).fontColor('#FFFFFF').backgroundColor('#FF9800')
                      .borderRadius(4).padding({ left: 4, right: 4, top: 1, bottom: 1 })
                  }
                  Text(record.days_remaining === 0 ? '⚠️ 今天到期！' : `还剩 ${record.days_remaining} 天`)
                    .fontSize(12).fontColor(record.days_remaining === 0 ? '#F44336' : '#FF9800')
                    .margin({ left: record.book_type === 'rare' ? 6 : 0 })
                }.margin({ top: 4 })
              }.layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: 10 })

              // 状态指示
              Column() {
                if (record.days_remaining === 0) {
                  Text('紧急').fontSize(11).fontColor('#FFFFFF').backgroundColor('#F44336')
                    .borderRadius(8).padding({ left: 8, right: 8, top: 2, bottom: 2 })
                } else if (record.days_remaining <= 1) {
                  Text('即将到期').fontSize(11).fontColor('#FFFFFF').backgroundColor('#FF9800')
                    .borderRadius(8).padding({ left: 8, right: 8, top: 2, bottom: 2 })
                } else {
                  Text('提醒').fontSize(11).fontColor('#FF9800').backgroundColor('#FFF3E0')
                    .borderRadius(8).padding({ left: 8, right: 8, top: 2, bottom: 2 })
                }
              }
            }.width('100%').margin({ top: 10 })
          })
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 12, bottom: 16 })
        .backgroundColor('#FFFFFF')
        .borderRadius(12)
        .margin({ left: 16, right: 16 })
        .shadow({ radius: 4, color: '#1A000000', offsetY: 2 })
      }

      // 热门图书标题
      Row() {
        Text('热门图书')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
        Blank()
        Text('查看更多 >')
          .fontSize(14)
          .fontColor('#2196F3')
          .onClick(() => {
            this.currentIndex = 1;
          })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 10 })

      // 热门图书列表（横向滚动）
      if (this.hotBooks.length > 0) {
        Scroll() {
          Row() {
            ForEach(this.hotBooks, (book: Book) => {
              Column() {
                // 封面
                Column() {
                  Text(book.title.substring(0, 1))
                    .fontSize(24)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#FFFFFF')
                }
                .width(80)
                .height(110)
                .borderRadius(8)
                .backgroundColor(book.is_rare ? '#FF9800' : '#2196F3')
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)

                // 书名
                Text(book.title)
                  .fontSize(13)
                  .fontColor('#333333')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(80)
                  .margin({ top: 6 })

                // 作者
                Text(book.author)
                  .fontSize(11)
                  .fontColor('#999999')
                  .maxLines(1)
                  .width(80)
              }
              .margin({ right: 12 })
              .onClick(() => {
                AppStorage.setOrCreate<number>('bookId', book.id);
                router.pushUrl({ url: 'pages/BookDetail' });
              })
            })
          }
          .padding({ left: 20, right: 20, top: 8, bottom: 16 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .width('100%')
      }
    }
    .width('100%')
  }

  // 快捷入口
  @Builder QuickEntry(title: string, icon: Resource, color: string, action: () => void) {
    Column() {
      Stack() {
        Circle()
          .width(50)
          .height(50)
          .fill(color + '15')
        SymbolGlyph(icon)
          .fontSize(24)
          .fontColor([color])
      }
      Text(title)
        .fontSize(13)
        .fontColor('#333333')
        .margin({ top: 8 })
    }
    .onClick(action)
  }

  // 个人中心头部
  @Builder ProfileHeader() {
    Column() {
      if (this.isLoggedIn && this.currentUser) {
        Row() {
          Circle()
            .width(60)
            .height(60)
            .fill('#FFFFFF33')
          Column() {
            Text(this.currentUser.name)
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
            Text(`学号: ${this.currentUser.student_id}`)
              .fontSize(14)
              .fontColor('#FFFFFFCC')
              .margin({ top: 4 })
          }
          .alignItems(HorizontalAlign.Start)
          .margin({ left: 16 })
        }
        .width('100%')
        .padding(20)
      } else {
        Column() {
          Circle()
            .width(60)
            .height(60)
            .fill('#FFFFFF33')
          Text('未登录')
            .fontSize(18)
            .fontColor('#FFFFFF')
            .margin({ top: 8 })
          Button('登录')
            .fontSize(14)
            .width(100)
            .height(32)
            .margin({ top: 8 })
            .onClick(() => { this.showLogin = true; })
        }
        .width('100%')
        .padding(20)
      }
    }
    .width('100%')
    .linearGradient({
      direction: GradientDirection.Right,
      colors: [['#1976D2', 0.0], ['#2196F3', 1.0]]
    })
  }

  // 个人中心内容
  @Builder ProfileContent() {
    Column() {
      if (this.isLoggedIn) {
        Button('查看借阅记录')
          .width('90%')
          .height(45)
          .margin({ top: 20 })
          .onClick(() => {
            router.pushUrl({ url: 'pages/MyBorrow' });
          })
        Button('我的收藏')
          .width('90%')
          .height(45)
          .margin({ top: 12 })
          .backgroundColor('#AD1457')
          .onClick(() => {
            router.pushUrl({ url: 'pages/Favorites' });
          })
        Button('退出登录')
          .width('90%')
          .height(45)
          .margin({ top: 12 })
          .backgroundColor('#FF5252')
          .onClick(() => { this.logout(); })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }
}

// ============ 图书列表页面组件 ============
@Component
struct BookListPage {
  @Prop @Watch('onRefreshChange') refreshTrigger: number = 0;
  @State books: Book[] = [];
  @State categories: Category[] = [];
  @State keyword: string = '';
  @State selectedCategoryId: number = 0;
  @State isLoading: boolean = false;
  @State searchTimer: number = -1;

  aboutToAppear(): void {
    this.loadCategories();
    this.loadBooks();
  }

  onRefreshChange(): void {
    this.loadBooks();
  }

  private async loadCategories(): Promise<void> {
    try {
      const result = await ApiService.getCategories();
      if (result.code === 200) {
        this.categories = result.data;
      }
    } catch (e) {
      console.error('加载分类失败');
    }
  }

  // 延迟搜索，避免频繁请求
  private debounceSearch(): void {
    if (this.searchTimer >= 0) {
      clearTimeout(this.searchTimer);
    }
    const timer = setTimeout(() => {
      this.loadBooks();
    }, 300);
    this.searchTimer = timer as number;
  }

  private async loadBooks(): Promise<void> {
    this.isLoading = true;
    try {
      const categoryId = this.selectedCategoryId > 0 ? this.selectedCategoryId : undefined;
      const kw = this.keyword || undefined;
      const result = await ApiService.getBooks(1, 50, categoryId, kw);
      if (result.code === 200) {
        this.books = result.data.list;
      }
    } catch (e) {
      console.error('加载图书失败');
    }
    this.isLoading = false;
  }

  build() {
    Column() {
      // 搜索栏（实时搜索）
      Row() {
        TextInput({ placeholder: '输入书名、作者、ISBN搜索...', text: this.keyword })
          .layoutWeight(1)
          .height(40)
          .borderRadius(20)
          .backgroundColor('#F5F5F5')
          .onChange((value: string) => {
            this.keyword = value;
            this.debounceSearch();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16 })

      // 分类标签（竖向网格，一行4个）
      Column() {
        // 第一行：全部 + 前3个分类
        Row() {
          this.CategoryTag('全部', 0)
          if (this.categories.length > 0) { this.CategoryTag(this.categories[0].name, this.categories[0].id) }
          if (this.categories.length > 1) { this.CategoryTag(this.categories[1].name, this.categories[1].id) }
          if (this.categories.length > 2) { this.CategoryTag(this.categories[2].name, this.categories[2].id) }
        }.width('100%').padding({ left: 16, right: 16, top: 8 })

        // 第二行
        Row() {
          if (this.categories.length > 3) { this.CategoryTag(this.categories[3].name, this.categories[3].id) }
          if (this.categories.length > 4) { this.CategoryTag(this.categories[4].name, this.categories[4].id) }
          if (this.categories.length > 5) { this.CategoryTag(this.categories[5].name, this.categories[5].id) }
          if (this.categories.length > 6) { this.CategoryTag(this.categories[6].name, this.categories[6].id) }
        }.width('100%').padding({ left: 16, right: 16 })

        // 第三行（剩余分类）
        Row() {
          if (this.categories.length > 7) { this.CategoryTag(this.categories[7].name, this.categories[7].id) }
        }.width('100%').padding({ left: 16, right: 16, bottom: 8 })
      }
      .width('100%')
      .backgroundColor('#FFFFFF')

      // 图书列表
      if (this.isLoading) {
        Column() {
          LoadingProgress().width(40).height(40)
        }.layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.books.length === 0) {
        Column() {
          Text('📚').fontSize(48)
          Text('暂无图书').fontSize(16).fontColor('#999999').margin({ top: 12 })
        }.layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List({ space: 12 }) {
          ForEach(this.books, (book: Book) => {
            ListItem() {
              this.BookCard(book)
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 16, right: 16, top: 12 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }

  @Builder CategoryTag(name: string, id: number) {
    Text(name)
      .fontSize(13)
      .fontColor(this.selectedCategoryId === id ? '#FFFFFF' : '#666666')
      .backgroundColor(this.selectedCategoryId === id ? '#2196F3' : '#EEEEEE')
      .borderRadius(15)
      .padding({ left: 16, right: 16, top: 6, bottom: 6 })
      .margin({ right: 8, bottom: 8 })
      .layoutWeight(1)
      .textAlign(TextAlign.Center)
      .onClick(() => {
        this.selectedCategoryId = id;
        this.loadBooks();
      })
  }

  @Builder BookCard(book: Book) {
    Row() {
      // 封面占位
      Column() {
        Text(book.title.substring(0, 1))
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
      }
      .width(70)
      .height(95)
      .borderRadius(8)
      .backgroundColor('#2196F3')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      // 图书信息
      Column() {
        Text(book.title)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(book.author)
          .fontSize(13)
          .fontColor('#666666')
          .margin({ top: 4 })
          .maxLines(1)
        Row() {
          Text(book.category_name || '未分类')
            .fontSize(11)
            .fontColor('#2196F3')
            .backgroundColor('#E3F2FD')
            .borderRadius(4)
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          Blank()
          Text(book.available_copies > 0 ? `可借: ${book.available_copies}` : '已借完')
            .fontSize(12)
            .fontColor(book.available_copies > 0 ? '#4CAF50' : '#FF5252')
        }
        .width('100%')
        .margin({ top: 6 })

        Row() {
          Text(`⭐ ${book.rating}`)
            .fontSize(12)
            .fontColor('#FF9800')
          Blank()
          Text(book.publisher)
            .fontSize(11)
            .fontColor('#999999')
        }
        .width('100%')
        .margin({ top: 4 })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 })
    }
    .width('100%')
    .padding(12)
    .borderRadius(12)
    .backgroundColor('#FFFFFF')
    .shadow({ radius: 4, color: '#1A000000', offsetY: 2 })
    .onClick(() => {
      AppStorage.setOrCreate<number>('bookId', book.id);
      router.pushUrl({ url: 'pages/BookDetail' });
    })
  }
}

// ============ 图书推荐页面组件 ============
@Component
struct BookRecommendPage {
  @Prop @Watch('onRefreshChange') refreshTrigger: number = 0;
  @State books: Book[] = [];
  @State isLoading: boolean = false;
  @State isLoggedIn: boolean = false;

  aboutToAppear(): void {
    this.loadData();
  }

  onRefreshChange(): void {
    this.loadData();
  }

  private loadData(): void {
    const saved = AppStorage.get<string>('currentUser');
    if (saved) {
      this.isLoggedIn = true;
      this.loadRecommendations();
    }
  }

  private async loadRecommendations(): Promise<void> {
    const saved = AppStorage.get<string>('currentUser');
    if (!saved) return;
    const user = JSON.parse(saved) as UserInfo;
    this.isLoading = true;
    try {
      const result = await ApiService.getRecommendations(user.id);
      if (result.code === 200) {
        this.books = result.data;
      }
    } catch (e) {
      console.error('加载推荐失败');
    }
    this.isLoading = false;
  }

  build() {
    Column() {
      // 标题
      Row() {
        Text('为你推荐')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 40, bottom: 10 })

      if (!this.isLoggedIn) {
        Column() {
          Text('请先登录查看推荐')
            .fontSize(16)
            .fontColor('#999999')
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.isLoading) {
        Column() {
          LoadingProgress().width(50).height(50)
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 12 }) {
          ForEach(this.books, (book: Book) => {
            ListItem() {
              this.RecommendCard(book)
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 16, right: 16 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }

  @Builder RecommendCard(book: Book) {
    Row() {
      Column() {
        Text(book.title.substring(0, 1))
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
      }
      .width(70)
      .height(95)
      .borderRadius(8)
      .backgroundColor('#E91E63')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      Column() {
        Text(book.title)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(book.author)
          .fontSize(13)
          .fontColor('#666666')
          .margin({ top: 4 })
        Row() {
          Text(`⭐ ${book.rating}`)
            .fontSize(12)
            .fontColor('#FF9800')
          Blank()
          Text(book.available_copies > 0 ? '可借' : '已借完')
            .fontSize(12)
            .fontColor(book.available_copies > 0 ? '#4CAF50' : '#FF5252')
        }
        .width('100%')
        .margin({ top: 6 })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 })
    }
    .width('100%')
    .padding(12)
    .borderRadius(12)
    .backgroundColor('#FFFFFF')
    .shadow({ radius: 4, color: '#1A000000', offsetY: 2 })
    .onClick(() => {
      AppStorage.setOrCreate<number>('bookId', book.id);
      router.pushUrl({ url: 'pages/BookDetail' });
    })
  }
}
