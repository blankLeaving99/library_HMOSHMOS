import { router } from '@kit.ArkUI';
import { Book, Category, CategoryColor } from '../model/DataModel';
import { ApiService, BookBody, ApiCodeResult } from '../service/ApiService';

@Entry
@Component
struct AdminBookManage {
  @State books: Book[] = [];
  @State categories: Category[] = [];
  @State keyword: string = '';
  @State selectedCategoryId: number = 0;
  @State isLoading: boolean = false;
  @State searchTimer: number = -1;
  @State showAddDialog: boolean = false;
  @State editBook: Book | null = null;
  // 表单字段
  @State formTitle: string = '';
  @State formAuthor: string = '';
  @State formPublisher: string = '';
  @State formIsbn: string = '';
  @State formCategoryId: number = 1;
  @State formDesc: string = '';
  @State formCopies: string = '1';
  @State formRating: string = '0';
  @State formIsRare: boolean = false;
  @State formMessage: string = '';

  aboutToAppear(): void {
    this.loadCategories();
    this.loadBooks();
  }

  onPageShow(): void {
    this.loadBooks();
  }

  private async loadCategories(): Promise<void> {
    try {
      const result = await ApiService.getCategories();
      if (result.code === 200) { this.categories = result.data; }
    } catch (e) { /* ignore */ }
  }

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
      const kw = this.keyword || undefined;
      const catId = this.selectedCategoryId > 0 ? this.selectedCategoryId : undefined;
      const result = await ApiService.getBooks(1, 100, catId, kw);
      if (result.code === 200) { this.books = result.data.list; }
    } catch (e) { /* ignore */ }
    this.isLoading = false;
  }

  private resetForm(): void {
    this.formTitle = ''; this.formAuthor = ''; this.formPublisher = '';
    this.formIsbn = ''; this.formCategoryId = 1; this.formDesc = '';
    this.formCopies = '1'; this.formRating = '0'; this.formIsRare = false;
    this.formMessage = '';
    this.editBook = null;
  }

  private openAdd(): void {
    this.resetForm();
    this.showAddDialog = true;
  }

  private openEdit(book: Book): void {
    this.editBook = book;
    this.formTitle = book.title; this.formAuthor = book.author;
    this.formPublisher = book.publisher; this.formIsbn = book.isbn;
    this.formCategoryId = book.category_id; this.formDesc = book.description;
    this.formCopies = book.total_copies.toString();
    this.formRating = book.rating.toString();
    this.formIsRare = book.is_rare === 1;
    this.formMessage = '';
    this.showAddDialog = true;
  }

  private async saveBook(): Promise<void> {
    if (!this.formTitle || !this.formAuthor) {
      this.formMessage = '书名和作者不能为空'; return;
    }
    const body: BookBody = {
      title: this.formTitle, author: this.formAuthor, publisher: this.formPublisher,
      isbn: this.formIsbn, category_id: this.formCategoryId, description: this.formDesc,
      total_copies: Number(this.formCopies) || 1, rating: Number(this.formRating) || 0,
      is_rare: this.formIsRare ? 1 : 0
    };
    try {
      let result: ApiCodeResult;
      if (this.editBook) {
        result = await ApiService.updateBook(this.editBook.id, body);
      } else {
        result = await ApiService.addBook(body);
      }
      if (result.code === 200) {
        this.showAddDialog = false;
        this.loadBooks();
      } else {
        this.formMessage = result.message || '操作失败';
      }
    } catch (e) {
      this.formMessage = '网络错误';
    }
  }

  private async deleteBook(book: Book): Promise<void> {
    try {
      const result = await ApiService.deleteBook(book.id);
      if (result.code === 200) {
        this.loadBooks();
      }
    } catch (e) { /* ignore */ }
  }

  build() {
    Stack() {
    Column() {
      // 顶部
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor(['#FFFFFF'])
          .onClick(() => router.back())
        Text('图书管理').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').margin({ left: 8 })
        Blank()
        Text(`共${this.books.length}本`).fontSize(13).fontColor('#FFFFFFDD')
      }.width('100%').height(50).padding({ left: 16, right: 16 })
        .linearGradient({ direction: GradientDirection.Right, colors: [['#1565C0', 0.0], ['#1976D2', 1.0]] })

      // 操作按钮栏（明显的添加 + 批量导入）
      Row() {
        Button('＋ 添加图书')
          .layoutWeight(1).height(42).fontSize(14).borderRadius(8)
          .backgroundColor('#2196F3')
          .onClick(() => this.openAdd())
        Button('📋 批量导入')
          .layoutWeight(1).height(42).fontSize(14).borderRadius(8).margin({ left: 10 })
          .backgroundColor('#4CAF50')
          .onClick(() => router.pushUrl({ url: 'pages/AdminBatchImport' }))
      }.width('100%').padding({ left: 16, right: 16, top: 12 })

      // 搜索
      Row() {
        TextInput({ placeholder: '输入书名、作者、ISBN搜索...', text: this.keyword })
          .layoutWeight(1).height(38).borderRadius(19).backgroundColor('#F5F5F5')
          .onChange((v: string) => { this.keyword = v; this.debounceSearch(); })
      }.width('100%').padding({ left: 16, right: 16, top: 10 })

      // 分类标签
      Column() {
        Row() {
          this.CategoryTag('全部', 0)
          if (this.categories.length > 0) { this.CategoryTag(this.categories[0].name, this.categories[0].id) }
          if (this.categories.length > 1) { this.CategoryTag(this.categories[1].name, this.categories[1].id) }
          if (this.categories.length > 2) { this.CategoryTag(this.categories[2].name, this.categories[2].id) }
        }.width('100%').padding({ left: 16, right: 16, top: 8 })

        Row() {
          if (this.categories.length > 3) { this.CategoryTag(this.categories[3].name, this.categories[3].id) }
          if (this.categories.length > 4) { this.CategoryTag(this.categories[4].name, this.categories[4].id) }
          if (this.categories.length > 5) { this.CategoryTag(this.categories[5].name, this.categories[5].id) }
          if (this.categories.length > 6) { this.CategoryTag(this.categories[6].name, this.categories[6].id) }
        }.width('100%').padding({ left: 16, right: 16 })

        Row() {
          if (this.categories.length > 7) { this.CategoryTag(this.categories[7].name, this.categories[7].id) }
        }.width('100%').padding({ left: 16, right: 16, bottom: 8 })
      }.width('100%').backgroundColor('#FFFFFF')

      // 图书列表
      if (this.isLoading) {
        Column() { LoadingProgress().width(50).height(50) }.layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.books, (book: Book) => {
            ListItem() {
              Row() {
                Column() {
                  Text(CategoryColor.getEmoji(book.category_id)).fontSize(20)
                }.width(45).height(60).borderRadius(6)
                  .linearGradient({ direction: GradientDirection.Bottom, colors: CategoryColor.getColor(book.category_id) })
                  .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)

                Column() {
                  Row() {
                    Text(book.title).fontSize(15).fontWeight(FontWeight.Bold).maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
                    if (book.is_rare) {
                      Text('典藏').fontSize(10).fontColor('#FFFFFF').backgroundColor('#FF9800')
                        .borderRadius(4).padding({ left: 4, right: 4, top: 1, bottom: 1 }).margin({ left: 4 })
                    }
                  }.width('100%')
                  Text(book.author).fontSize(12).fontColor('#666666').margin({ top: 2 })
                  Row() {
                    Text(`库存: ${book.available_copies}/${book.total_copies}`).fontSize(12)
                      .fontColor(book.available_copies > 0 ? '#4CAF50' : '#FF5252')
                    Blank()
                    Text(`⭐${book.rating}`).fontSize(12).fontColor('#FF9800')
                  }.width('100%').margin({ top: 4 })
                }.layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: 10 })

                Column() {
                  Text('编辑').fontSize(12).fontColor('#2196F3').padding(6)
                    .onClick(() => this.openEdit(book))
                  Text('删除').fontSize(12).fontColor('#FF5252').padding(6)
                    .onClick(() => this.deleteBook(book))
                }
              }.width('100%').padding(10).borderRadius(10).backgroundColor('#FFFFFF')
                .shadow({ radius: 3, color: '#1A000000', offsetY: 1 })
            }
          })
        }.width('100%').layoutWeight(1).padding({ left: 16, right: 16, top: 12 })
      }

      // 底部导航栏
      this.AdminNavBar(1)
    }.width('100%').height('100%').backgroundColor('#F5F5F5')

    // 添加/编辑弹窗（全屏居中覆盖）
    if (this.showAddDialog) {
      Column() {
        Column() {
          Text(this.editBook ? '编辑图书' : '添加图书')
            .fontSize(18).fontWeight(FontWeight.Bold).margin({ bottom: 16 })

          Scroll() {
            Column() {
              this.FormField('书名', this.formTitle, (v: string) => { this.formTitle = v; })
              this.FormField('作者', this.formAuthor, (v: string) => { this.formAuthor = v; })
              this.FormField('出版社', this.formPublisher, (v: string) => { this.formPublisher = v; })
              this.FormField('ISBN', this.formIsbn, (v: string) => { this.formIsbn = v; })
              this.FormField('简介', this.formDesc, (v: string) => { this.formDesc = v; })
              this.FormField('总册数', this.formCopies, (v: string) => { this.formCopies = v; })
              this.FormField('评分(0-5)', this.formRating, (v: string) => { this.formRating = v; })

              Text('分类').fontSize(13).fontColor('#666666').width('100%').margin({ top: 8 })
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.categories, (cat: Category) => {
                  Text(cat.name).fontSize(12)
                    .fontColor(this.formCategoryId === cat.id ? '#FFFFFF' : '#666666')
                    .backgroundColor(this.formCategoryId === cat.id ? '#2196F3' : '#EEEEEE')
                    .borderRadius(12).padding({ left: 12, right: 12, top: 4, bottom: 4 })
                    .margin(4)
                    .onClick(() => { this.formCategoryId = cat.id; })
                })
              }.width('100%').margin({ top: 4 })

              Row() {
                Text('典藏书籍').fontSize(13).fontColor('#666666')
                Blank()
                Toggle({ type: ToggleType.Switch, isOn: this.formIsRare })
                  .onChange((isOn: boolean) => { this.formIsRare = isOn; })
              }.width('100%').margin({ top: 12 })
            }
          }.height(300)

          if (this.formMessage) {
            Text(this.formMessage).fontSize(13).fontColor('#FF5252').margin({ top: 8 })
          }

          Row() {
            Button('取消').layoutWeight(1).height(40).backgroundColor('#EEEEEE').fontColor('#666666')
              .onClick(() => { this.showAddDialog = false; })
            Button('保存').layoutWeight(1).height(40).margin({ left: 12 })
              .onClick(() => this.saveBook())
          }.width('100%').margin({ top: 16 })
        }.width(320).padding(20).borderRadius(16).backgroundColor('#FFFFFF').constraintSize({ maxHeight: 500 })
      }.width('100%').height('100%').backgroundColor('#66000000')
        .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
        .onClick(() => { this.showAddDialog = false; })
    }
    }.width('100%').height('100%')
  }

  @Builder FormField(label: string, value: string, onChange: (v: string) => void) {
    Column() {
      Text(label).fontSize(13).fontColor('#666666').width('100%')
      TextInput({ text: value }).width('100%').height(38).margin({ top: 4 }).onChange(onChange)
    }.width('100%').margin({ top: 8 })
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

  // 管理员底部导航栏
  @Builder AdminNavBar(activeIndex: number) {
    Row() {
      this.NavItem('📊', '数据', 0, activeIndex === 0, () => router.pushUrl({ url: 'pages/AdminAnalytics' }))
      this.NavItem('📚', '图书', 1, activeIndex === 1, () => {})
      this.NavItem('📋', '借阅', 2, activeIndex === 2, () => router.pushUrl({ url: 'pages/AdminBorrowManage' }))
      this.NavItem('👥', '用户', 3, activeIndex === 3, () => router.pushUrl({ url: 'pages/AdminUserManage' }))
    }.width('100%').height(55).backgroundColor('#FFFFFF')
      .borderWidth({ top: 0.5 }).borderColor('#E0E0E0')
  }

  @Builder NavItem(emoji: string, label: string, index: number, isActive: boolean, action: () => void) {
    Column() {
      Text(emoji).fontSize(20)
      Text(label).fontSize(11).fontColor(isActive ? '#1976D2' : '#999999')
        .fontWeight(isActive ? FontWeight.Bold : FontWeight.Normal)
    }.layoutWeight(1).height('100%').justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    .onClick(action)
  }
}
