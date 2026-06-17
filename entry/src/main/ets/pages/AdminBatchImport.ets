import { router } from '@kit.ArkUI';
import { ApiService, BookBody, ApiCodeResult } from '../service/ApiService';

interface BookImportItem {
  title: string;
  author: string;
  publisher: string;
  isbn: string;
  category: string;
  description: string;
  total_copies: number;
  rating: number;
  is_rare: boolean;
}

interface ImportError {
  row: number;
  title: string;
  errors: string[];
}

@Entry
@Component
struct AdminBatchImport {
  @State importText: string = '';
  @State isLoading: boolean = false;
  @State resultMessage: string = '';
  @State isSuccess: boolean = false;
  @State showResult: boolean = false;
  @State previewBooks: BookImportItem[] = [];
  @State showPreview: boolean = false;
  @State importErrors: ImportError[] = [];
  @State successCount: number = 0;
  @State failCount: number = 0;

  // 解析导入文本
  private parseImportText(): BookImportItem[] {
    const lines = this.importText.split('\n').filter(l => l.trim());
    const books: BookImportItem[] = [];

    for (const line of lines) {
      // 支持 CSV 格式：书名,作者,出版社,ISBN,分类,简介,册数,评分,典藏
      const parts = line.split(',').map(p => p.trim().replace(/^"|"$/g, ''));
      if (parts.length >= 2 && parts[0] && parts[1]) {
        books.push({
          title: parts[0],
          author: parts[1],
          publisher: parts[2] || '',
          isbn: parts[3] || '',
          category: parts[4] || '',
          description: parts[5] || '',
          total_copies: parseInt(parts[6]) || 1,
          rating: parseFloat(parts[7]) || 0,
          is_rare: parts[8] === '是' || parts[8] === '1' || parts[8] === 'true'
        });
      }
    }
    return books;
  }

  // 预览
  private preview(): void {
    this.previewBooks = this.parseImportText();
    this.showPreview = true;
  }

  // 执行导入
  private async doImport(): Promise<void> {
    const books = this.parseImportText();
    if (books.length === 0) {
      this.resultMessage = '没有有效的图书数据';
      this.isSuccess = false;
      this.importErrors = [];
      this.showResult = true;
      return;
    }

    this.isLoading = true;
    this.importErrors = [];
    this.successCount = 0;
    this.failCount = 0;

    try {
      const importBooks: BookBody[] = [];
      for (const b of books) {
        importBooks.push({
          title: b.title,
          author: b.author,
          publisher: b.publisher,
          isbn: b.isbn,
          category_id: 0,
          description: b.description,
          total_copies: b.total_copies,
          rating: b.rating,
          is_rare: b.is_rare ? 1 : 0
        });
      }

      const result = await ApiService.batchImportBooks(importBooks);
      if (result.code === 200) {
        this.resultMessage = result.message || '导入成功';
        this.isSuccess = true;
        // 解析返回数据
        if (result.data !== undefined && typeof result.data === 'object') {
          const data = result.data as Record<string, Object>;
          if (data['success'] !== undefined) {
            this.successCount = data['success'] as number;
          }
          if (data['fail'] !== undefined) {
            this.failCount = data['fail'] as number;
          }
          if (data['errors'] !== undefined && Array.isArray(data['errors'])) {
            this.importErrors = data['errors'] as ImportError[];
          }
        }
        // 有失败项时标记为部分成功
        if (this.failCount > 0) {
          this.isSuccess = false;
        }
      } else {
        this.resultMessage = result.message || '导入失败';
        this.isSuccess = false;
        // 解析详细错误
        if (result.data !== undefined && typeof result.data === 'object') {
          const data = result.data as Record<string, Object>;
          if (data['success'] !== undefined) {
            this.successCount = data['success'] as number;
          }
          if (data['fail'] !== undefined) {
            this.failCount = data['fail'] as number;
          }
          if (data['errors'] !== undefined && Array.isArray(data['errors'])) {
            this.importErrors = data['errors'] as ImportError[];
          }
        }
      }
    } catch (e) {
      this.resultMessage = '网络错误';
      this.isSuccess = false;
      this.importErrors = [];
    }
    this.isLoading = false;
    this.showResult = true;
  }

  // 加载示例数据
  private loadExample(): void {
    this.importText = `深入理解计算机系统,Randal E. Bryant,机械工业出版社,9787111544937,计算机科学,程序员必读经典,3,4.8,否
算法导论,Thomas H. Cormen,机械工业出版社,9787111407010,计算机科学,全面介绍计算机算法的经典教材,2,4.7,是
红楼梦,曹雪芹,人民文学出版社,9787020002207,文学小说,中国古典四大名著之一,5,4.9,是`;
  }

  build() {
    Stack() {
      Column() {
        // 顶部
        Row() {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor(['#FFFFFF'])
            .onClick(() => router.back())
          Text('批量导入图书').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').margin({ left: 8 })
          Blank()
        }.width('100%').height(50).padding({ left: 16, right: 16 })
          .linearGradient({ direction: GradientDirection.Right, colors: [['#1565C0', 0.0], ['#1976D2', 1.0]] })

        Scroll() {
          Column() {
            // 说明
            Column() {
              Text('📋 导入格式说明').fontSize(15).fontWeight(FontWeight.Bold).fontColor('#1565C0')
              Text('每行一本图书，字段用逗号分隔：').fontSize(13).fontColor('#666666').margin({ top: 8 })
              Text('书名,作者,出版社,ISBN,分类,简介,册数,评分,是否典藏').fontSize(12).fontColor('#999999')
                .margin({ top: 4 }).fontFamily('monospace')
              Text('示例：').fontSize(13).fontColor('#666666').margin({ top: 8 })
              Text('三体,刘慈欣,重庆出版社,9787536692930,文学小说,科幻巨作,5,4.9,是')
                .fontSize(11).fontColor('#4CAF50').fontFamily('monospace')
            }.width('100%').padding(16).backgroundColor('#F5F5F5').borderRadius(12)

            // 输入区域
            Column() {
              Row() {
                Text('图书数据').fontSize(15).fontWeight(FontWeight.Bold)
                Blank()
                Text('加载示例').fontSize(12).fontColor('#2196F3')
                  .onClick(() => this.loadExample())
              }.width('100%').margin({ bottom: 8 })

              TextInput({ text: this.importText, placeholder: '请输入图书数据，每行一本...\n格式：书名,作者,出版社,ISBN,分类,简介,册数,评分,是否典藏' })
                .width('100%')
                .height(200)
                .borderRadius(8)
                .backgroundColor('#FFFFFF')
                .onChange((value: string) => { this.importText = value; })
            }.width('100%').margin({ top: 16 })

            // 预览区域
            if (this.showPreview && this.previewBooks.length > 0) {
              Column() {
                Row() {
                  Text(`预览 (${this.previewBooks.length}本)`).fontSize(15).fontWeight(FontWeight.Bold)
                  Blank()
                  Text('收起').fontSize(12).fontColor('#999999')
                    .onClick(() => { this.showPreview = false; })
                }.width('100%').margin({ bottom: 8 })

                ForEach(this.previewBooks, (book: BookImportItem, index?: number) => {
                  Row() {
                    Text(`${(index || 0) + 1}.`).fontSize(12).fontColor('#999999').width(24)
                    Column() {
                      Text(book.title).fontSize(14).fontWeight(FontWeight.Bold)
                      Text(`${book.author} | ${book.publisher}`).fontSize(12).fontColor('#666666')
                    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                    if (book.is_rare) {
                      Text('典藏').fontSize(10).fontColor('#FFFFFF').backgroundColor('#FF9800')
                        .borderRadius(4).padding({ left: 4, right: 4, top: 1, bottom: 1 })
                    }
                  }.width('100%').padding({ top: 6, bottom: 6 })
                })
              }.width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(12).margin({ top: 16 })
            }

            // 操作按钮
            Row() {
              Button('预览')
                .layoutWeight(1).height(44).fontSize(15)
                .backgroundColor('#EEEEEE').fontColor('#333333')
                .onClick(() => this.preview())
              Button(this.isLoading ? '导入中...' : '开始导入')
                .layoutWeight(1).height(44).fontSize(15).margin({ left: 12 })
                .enabled(!this.isLoading)
                .onClick(() => this.doImport())
            }.width('100%').margin({ top: 24 })

            // 提示
            Text('提示：导入时会自动匹配分类名称，如果分类不存在则设为未分类')
              .fontSize(12).fontColor('#999999').margin({ top: 12 })
          }.width('100%').padding(16)
        }.layoutWeight(1)
      }.width('100%').height('100%').backgroundColor('#F5F5F5')

      // 结果弹窗
      if (this.showResult) {
        Column() {
          Column() {
            // 标题区域
            SymbolGlyph(this.isSuccess ? $r('sys.symbol.checkmark_circle') : $r('sys.symbol.xmark_circle'))
              .fontSize(48)
              .fontColor([this.isSuccess ? '#4CAF50' : '#FF5252'])

            // 汇总信息
            if (this.successCount > 0 || this.failCount > 0) {
              Row() {
                if (this.successCount > 0) {
                  Text(`成功 ${this.successCount} 本`).fontSize(14).fontColor('#4CAF50')
                }
                if (this.successCount > 0 && this.failCount > 0) {
                  Text('  |  ').fontSize(14).fontColor('#CCCCCC')
                }
                if (this.failCount > 0) {
                  Text(`失败 ${this.failCount} 本`).fontSize(14).fontColor('#FF5252')
                }
              }.margin({ top: 12 })
            }

            Text(this.resultMessage)
              .fontSize(15)
              .margin({ top: 8 })
              .textAlign(TextAlign.Center)

            // 详细错误列表
            if (this.importErrors.length > 0) {
              Column() {
                Text('失败详情：').fontSize(13).fontWeight(FontWeight.Bold).fontColor('#FF5252')
                  .width('100%').margin({ top: 12, bottom: 6 })

                Scroll() {
                  Column() {
                    ForEach(this.importErrors, (err: ImportError, index?: number) => {
                      Column() {
                        Row() {
                          Text(`第${err.row}行`).fontSize(12).fontColor('#FF5252')
                            .fontWeight(FontWeight.Bold).width(50)
                          Text(err.title || '(空)').fontSize(12).fontColor('#333333')
                            .fontWeight(FontWeight.Bold).layoutWeight(1)
                        }.width('100%')

                        ForEach(err.errors, (msg: string) => {
                          Text(`• ${msg}`).fontSize(11).fontColor('#666666')
                            .width('100%').margin({ left: 50, top: 2 })
                        })
                      }.width('100%').padding({ top: 6, bottom: 6 })
                        .border({ width: { bottom: 1 }, color: '#F0F0F0' })
                    })
                  }.width('100%')
                }.height(Math.min(this.importErrors.length * 55, 200))
                  .width('100%')
              }.width('100%').margin({ top: 8 })
            }

            Button('确定')
              .width(120)
              .height(36)
              .margin({ top: 16 })
              .onClick(() => {
                this.showResult = false;
                this.importErrors = [];
                if (this.isSuccess) {
                  this.importText = '';
                  this.previewBooks = [];
                  this.showPreview = false;
                }
              })
          }
          .width(320)
          .padding(24)
          .borderRadius(16)
          .backgroundColor('#FFFFFF')
          .alignItems(HorizontalAlign.Center)
          .constraintSize({ maxHeight: 500 })
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .justifyContent(FlexAlign.Center)
        .onClick(() => { this.showResult = false; this.importErrors = []; })
      }
    }.width('100%').height('100%')
  }
}
