import { router } from '@kit.ArkUI';
import { Book, UserInfo } from '../model/DataModel';
import { ApiService, ReviewItem } from '../service/ApiService';

@Entry
@Component
struct BookDetail {
  @State bookId: number = 0;
  @State book: Book | null = null;
  @State isLoading: boolean = true;
  @State isLoggedIn: boolean = false;
  @State currentUser: UserInfo | null = null;
  @State borrowMessage: string = '';
  @State borrowSuccess: boolean = false;
  @State showBorrowResult: boolean = false;
  @State isFavorite: boolean = false;

  // 评论相关
  @State reviews: ReviewItem[] = [];
  @State avgRating: string = '0.0';
  @State reviewCount: number = 0;
  @State showReviewForm: boolean = false;
  @State myRating: number = 5;
  @State myComment: string = '';
  @State isSubmitting: boolean = false;
  @State reviewMessage: string = '';

  // 回复相关
  @State replyingTo: number = 0; // 正在回复的评论ID
  @State replyContent: string = '';

  // 编辑相关
  @State editingReview: number = 0; // 正在编辑的评论ID
  @State editContent: string = '';
  @State editRating: number = 5;

  aboutToAppear(): void {
    const storedId = AppStorage.get<number>('bookId');
    if (storedId !== undefined) {
      this.bookId = storedId;
      this.loadBookDetail();
      this.loadReviews();
    }

    const saved = AppStorage.get<string>('currentUser');
    if (saved) {
      this.currentUser = JSON.parse(saved) as UserInfo;
      this.isLoggedIn = true;
      this.checkFavorite();
    }
  }

  private async loadBookDetail(): Promise<void> {
    this.isLoading = true;
    try {
      const result = await ApiService.getBookDetail(this.bookId);
      if (result.code === 200) {
        this.book = result.data;
      }
    } catch (e) {
      console.error('加载图书详情失败');
    }
    this.isLoading = false;
  }

  private async loadReviews(): Promise<void> {
    try {
      const result = await ApiService.getBookReviews(this.bookId);
      if (result.code === 200) {
        this.reviews = result.data.reviews;
        this.avgRating = result.data.avg_rating;
        this.reviewCount = result.data.review_count;
      }
    } catch (e) { /* ignore */ }
  }

  private async checkFavorite(): Promise<void> {
    if (!this.currentUser || !this.bookId) return;
    try {
      const result = await ApiService.checkFavorite(this.currentUser.id, this.bookId);
      if (result.code === 200) {
        this.isFavorite = result.data.isFavorite;
      }
    } catch (e) { /* ignore */ }
  }

  private async toggleFavorite(): Promise<void> {
    if (!this.isLoggedIn || !this.currentUser) {
      this.borrowMessage = '请先登录';
      this.borrowSuccess = false;
      this.showBorrowResult = true;
      return;
    }
    try {
      if (this.isFavorite) {
        await ApiService.removeFavorite(this.bookId);
        this.isFavorite = false;
      } else {
        await ApiService.addFavorite(this.bookId);
        this.isFavorite = true;
      }
    } catch (e) { /* ignore */ }
  }

  // 提交评论
  private async submitReview(): Promise<void> {
    if (!this.isLoggedIn || !this.currentUser) {
      this.reviewMessage = '请先登录';
      return;
    }
    if (!this.myComment || this.myComment.length < 2) {
      this.reviewMessage = '评论内容至少2个字';
      return;
    }
    if (this.myComment.length > 500) {
      this.reviewMessage = '评论内容不能超过500字';
      return;
    }

    this.isSubmitting = true;
    this.reviewMessage = '';

    try {
      const result = await ApiService.submitReview(this.bookId, this.myRating, this.myComment);
      if (result.code === 200) {
        this.reviewMessage = result.message || '评论发布成功';
        this.showReviewForm = false;
        this.myComment = '';
        this.myRating = 5;
        this.loadReviews();
      } else {
        this.reviewMessage = result.message || '评论发布失败';
      }
    } catch (e) {
      this.reviewMessage = '网络错误';
    }
    this.isSubmitting = false;
  }

  // 提交回复
  private async submitReply(parentId: number): Promise<void> {
    if (!this.isLoggedIn || !this.currentUser) return;
    if (!this.replyContent || this.replyContent.length < 2) return;

    try {
      const result = await ApiService.submitReply(this.bookId, parentId, this.replyContent);
      if (result.code === 200) {
        this.replyContent = '';
        this.replyingTo = 0;
        this.loadReviews();
      }
    } catch (e) { /* ignore */ }
  }

  // 修改评论
  private async saveEdit(reviewId: number, hasRating: boolean): Promise<void> {
    if (!this.isLoggedIn || !this.currentUser) return;
    if (!this.editContent || this.editContent.length < 2) return;

    try {
      const result = await ApiService.updateReview(
        reviewId, this.editContent,
        hasRating ? this.editRating : undefined
      );
      if (result.code === 200) {
        this.editingReview = 0;
        this.editContent = '';
        this.loadReviews();
      }
    } catch (e) { /* ignore */ }
  }

  // 删除评论
  private async deleteReview(reviewId: number): Promise<void> {
    if (!this.isLoggedIn || !this.currentUser) return;

    try {
      const result = await ApiService.deleteReview(reviewId);
      if (result.code === 200) {
        this.loadReviews();
      }
    } catch (e) { /* ignore */ }
  }

  // 开始编辑
  private startEdit(review: ReviewItem): void {
    this.editingReview = review.id;
    this.editContent = review.content;
    this.editRating = review.rating || 5;
  }

  // 开始回复
  private startReply(reviewId: number): void {
    this.replyingTo = reviewId;
    this.replyContent = '';
  }

  private async doBorrow(): Promise<void> {
    if (!this.isLoggedIn || !this.currentUser) {
      this.borrowMessage = '请先登录';
      this.borrowSuccess = false;
      this.showBorrowResult = true;
      return;
    }
    if (!this.book || this.book.available_copies <= 0) {
      this.borrowMessage = '暂无可借副本';
      this.borrowSuccess = false;
      this.showBorrowResult = true;
      return;
    }
    try {
      const result = await ApiService.borrowBook(this.book.id);
      if (result.code === 200) {
        const isRare = this.book.is_rare === 1;
        const days = isRare ? 5 : 14;
        this.borrowMessage = `借阅成功！请在${days}天内归还`;
        this.borrowSuccess = true;
        this.loadBookDetail();
      } else {
        this.borrowMessage = result.message || '借阅失败';
        this.borrowSuccess = false;
      }
    } catch (e) {
      this.borrowMessage = '网络错误';
      this.borrowSuccess = false;
    }
    this.showBorrowResult = true;
  }

  private getBorrowBtnText(): string {
    if (!this.book) return '暂不可借';
    if (this.book.available_copies <= 0) return '暂不可借';
    if (this.book.is_rare === 1) {
      if (!this.isLoggedIn || !this.currentUser) return '登录后借阅';
      if (this.currentUser.role === 'admin') return '借阅典藏(5天)';
      if (this.currentUser.is_vip !== 1) return '仅VIP可借';
      return '借阅典藏(5天)';
    }
    return '立即借阅(14天)';
  }

  private canBorrow(): boolean {
    if (!this.book || this.book.available_copies <= 0) return false;
    if (this.book.is_rare === 1) {
      if (!this.isLoggedIn || !this.currentUser) return false;
      if (this.currentUser.role === 'admin') return true;
      if (this.currentUser.is_vip !== 1) return false;
    }
    return true;
  }

  private formatDate(dateStr: string): string {
    if (!dateStr) return '';
    const d = new Date(dateStr);
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
  }

  private isAuthor(userId: number): boolean {
    return this.currentUser !== null && this.currentUser.id === userId;
  }

  private isAdmin(): boolean {
    return this.currentUser !== null && this.currentUser.role === 'admin';
  }

  build() {
    Stack() {
      Column() {
        // 顶部导航栏
        Row() {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor(['#333333'])
            .onClick(() => router.back())
          Text('图书详情').fontSize(18).fontWeight(FontWeight.Bold).margin({ left: 8 })
          Blank()
        }.width('100%').height(50).padding({ left: 16, right: 16 }).backgroundColor('#FFFFFF')

        if (this.isLoading) {
          Column() { LoadingProgress().width(50).height(50) }.layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (!this.book) {
          Column() { Text('图书不存在').fontSize(16).fontColor('#999999') }.layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column() {
              // 封面区域
              Column() {
                Column() {
                  Text(this.book.title.substring(0, 1)).fontSize(48).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
                }.width(140).height(190).borderRadius(12)
                  .backgroundColor(this.book.is_rare ? '#FF9800' : '#2196F3')
                  .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
                  .shadow({ radius: 8, color: '#33000000', offsetY: 4 })

                Text(this.book.title).fontSize(22).fontWeight(FontWeight.Bold).fontColor('#333333').margin({ top: 16 })
                Text(this.book.author).fontSize(15).fontColor('#666666').margin({ top: 8 })

                if (this.book.is_rare) {
                  Text('🏛️ 典藏书籍').fontSize(14).fontColor('#FF9800').fontWeight(FontWeight.Bold)
                    .margin({ top: 8 }).padding({ left: 12, right: 12, top: 4, bottom: 4 })
                    .borderRadius(12).backgroundColor('#FFF3E0')
                }

                Row() {
                  Text('⭐').fontSize(18)
                  Text(this.avgRating).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#FF9800').margin({ left: 4 })
                  Text(`/5.0 (${this.reviewCount}条评价)`).fontSize(13).fontColor('#999999').margin({ left: 4 })
                }.margin({ top: 12 })
              }.width('100%').padding(20).alignItems(HorizontalAlign.Center)

              // 基本信息
              Column() {
                Text('基本信息').fontSize(17).fontWeight(FontWeight.Bold).margin({ bottom: 12 })
                this.InfoRow('出版社', this.book.publisher)
                this.InfoRow('ISBN', this.book.isbn)
                this.InfoRow('分类', this.book.category_name || '未分类')
                this.InfoRow('总馆藏', `${this.book.total_copies} 册`)
                this.InfoRow('可借数量', this.book.available_copies > 0 ? `${this.book.available_copies} 册` : '已借完')
                this.InfoRow('类型', this.book.is_rare ? '典藏书籍' : '普通书籍')
              }.width('100%').padding(20).backgroundColor('#FFFFFF').borderRadius(12).margin({ top: 12, left: 16, right: 16 })

              // 简介
              Column() {
                Text('内容简介').fontSize(17).fontWeight(FontWeight.Bold).margin({ bottom: 12 })
                Text(this.book.description || '暂无简介').fontSize(14).fontColor('#666666').lineHeight(22)
              }.width('100%').padding(20).backgroundColor('#FFFFFF').borderRadius(12).margin({ top: 12, left: 16, right: 16 })

              // ========== 评论区域 ==========
              Column() {
                Row() {
                  Text('读者评论').fontSize(17).fontWeight(FontWeight.Bold)
                  Blank()
                  Text(`(${this.reviewCount}条)`).fontSize(14).fontColor('#999999')
                }.width('100%').margin({ bottom: 12 })

                // 写评论按钮
                if (this.isLoggedIn) {
                  Button('写评论').width('100%').height(40).fontSize(14).backgroundColor('#2196F3').margin({ bottom: 16 })
                    .onClick(() => { this.showReviewForm = !this.showReviewForm; })
                } else {
                  Text('登录后可以发表评论').fontSize(13).fontColor('#999999').width('100%').margin({ bottom: 16 })
                }

                // 评论表单
                if (this.showReviewForm) {
                  Column() {
                    Text('我的评分').fontSize(14).fontColor('#333333').width('100%').margin({ bottom: 8 })
                    Row() {
                      ForEach([1, 2, 3, 4, 5], (star: number) => {
                        Text(star <= this.myRating ? '★' : '☆')
                          .fontSize(32).fontColor(star <= this.myRating ? '#FF9800' : '#CCCCCC')
                          .margin({ right: 8 }).onClick(() => { this.myRating = star; })
                      })
                      Text(`${this.myRating}分`).fontSize(14).fontColor('#FF9800').margin({ left: 8 })
                    }.width('100%').margin({ bottom: 12 })

                    TextInput({ text: this.myComment, placeholder: '分享你的阅读感受...' })
                      .width('100%').height(100).borderRadius(8).backgroundColor('#F5F5F5')
                      .onChange((value: string) => { this.myComment = value; })

                    if (this.reviewMessage) {
                      Text(this.reviewMessage).fontSize(13)
                        .fontColor(this.reviewMessage.includes('成功') ? '#4CAF50' : '#FF5252').margin({ top: 8 })
                    }

                    Row() {
                      Button('取消').layoutWeight(1).height(36).fontSize(14).backgroundColor('#EEEEEE').fontColor('#666666')
                        .onClick(() => { this.showReviewForm = false; this.reviewMessage = ''; })
                      Button(this.isSubmitting ? '发布中...' : '发布评论').layoutWeight(1).height(36).fontSize(14).margin({ left: 12 })
                        .enabled(!this.isSubmitting).onClick(() => { this.submitReview(); })
                    }.width('100%').margin({ top: 12 })
                  }.width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(12)
                    .shadow({ radius: 4, color: '#1A000000', offsetY: 2 }).margin({ bottom: 16 })
                }

                // 评论列表
                if (this.reviews.length === 0) {
                  Column() {
                    Text('💬').fontSize(48)
                    Text('暂无评论，快来抢沙发吧！').fontSize(14).fontColor('#999999').margin({ top: 8 })
                  }.width('100%').padding(30).alignItems(HorizontalAlign.Center)
                } else {
                  ForEach(this.reviews, (review: ReviewItem) => {
                    this.ReviewItemView(review, false)
                  })
                }
              }.width('100%').padding(20).backgroundColor('#F5F5F5').borderRadius(12).margin({ top: 12, left: 16, right: 16 })

              Row().height(80)
            }
          }.layoutWeight(1)

          // 底部操作栏
          Row() {
            Column() {
              SymbolGlyph(this.isFavorite ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'))
                .fontSize(24).fontColor([this.isFavorite ? '#FF5252' : '#999999'])
              Text(this.isFavorite ? '已收藏' : '收藏').fontSize(11)
                .fontColor(this.isFavorite ? '#FF5252' : '#999999').margin({ top: 2 })
            }.onClick(() => { this.toggleFavorite(); })
            Blank()
            Column() {
              Text(this.book.available_copies > 0 ? `可借 ${this.book.available_copies} 册` : '暂无可借')
                .fontSize(13).fontColor(this.book.available_copies > 0 ? '#4CAF50' : '#FF5252')
            }
            Blank()
            Button(this.getBorrowBtnText()).width(140).height(42).borderRadius(21).fontSize(14)
              .enabled(this.canBorrow())
              .backgroundColor(this.canBorrow() ? (this.book.is_rare ? '#FF9800' : '#2196F3') : '#CCCCCC')
              .onClick(() => { this.doBorrow(); })
          }.width('100%').height(65).padding({ left: 20, right: 20 }).backgroundColor('#FFFFFF')
            .shadow({ radius: 4, color: '#1A000000', offsetY: -2 })
        }
      }.width('100%').height('100%').backgroundColor('#F5F5F5')

      // 借阅结果弹窗
      if (this.showBorrowResult) {
        Column() {
          Column() {
            SymbolGlyph(this.borrowSuccess ? $r('sys.symbol.checkmark_circle') : $r('sys.symbol.xmark_circle'))
              .fontSize(48).fontColor([this.borrowSuccess ? '#4CAF50' : '#FF5252'])
            Text(this.borrowMessage).fontSize(16).margin({ top: 12 }).textAlign(TextAlign.Center)
            Button('确定').width(120).height(36).margin({ top: 20 })
              .onClick(() => { this.showBorrowResult = false; })
          }.width(280).padding(24).borderRadius(16).backgroundColor('#FFFFFF').alignItems(HorizontalAlign.Center)
        }.width('100%').height('100%').backgroundColor('#66000000').justifyContent(FlexAlign.Center)
          .onClick(() => { this.showBorrowResult = false; })
      }
    }.width('100%').height('100%')
  }

  // 评论/回复视图组件
  @Builder ReviewItemView(review: ReviewItem, isReply: boolean) {
    Column() {
      // 如果正在编辑
      if (this.editingReview === review.id) {
        Column() {
          if (!isReply && review.rating > 0) {
            Row() {
              ForEach([1, 2, 3, 4, 5], (star: number) => {
                Text(star <= this.editRating ? '★' : '☆')
                  .fontSize(24).fontColor(star <= this.editRating ? '#FF9800' : '#CCCCCC')
                  .margin({ right: 4 }).onClick(() => { this.editRating = star; })
              })
            }.margin({ bottom: 8 })
          }
          TextInput({ text: this.editContent, placeholder: '修改评论...' })
            .width('100%').height(80).borderRadius(8).backgroundColor('#F5F5F5')
            .onChange((value: string) => { this.editContent = value; })
          Row() {
            Button('取消').fontSize(12).height(32).backgroundColor('#EEEEEE').fontColor('#666666')
              .onClick(() => { this.editingReview = 0; })
            Button('保存').fontSize(12).height(32).margin({ left: 8 })
              .onClick(() => { this.saveEdit(review.id, !isReply && review.rating > 0); })
          }.margin({ top: 8 })
        }.width('100%').padding(12).backgroundColor('#FFF8E1').borderRadius(8)
      } else {
        // 正常显示
        Column() {
          Row() {
            Circle().width(isReply ? 28 : 36).height(isReply ? 28 : 36).fill('#E3F2FD')
            Column() {
              Row() {
                Text(review.user_name).fontSize(isReply ? 13 : 14).fontWeight(FontWeight.Bold)
                if (review.is_vip) {
                  Text('VIP').fontSize(10).fontColor('#FFFFFF').backgroundColor('#FF9800')
                    .borderRadius(4).padding({ left: 4, right: 4, top: 1, bottom: 1 }).margin({ left: 6 })
                }
              }
              if (!isReply && review.rating > 0) {
                Row() {
                  ForEach([1, 2, 3, 4, 5], (star: number) => {
                    Text(star <= review.rating ? '★' : '☆')
                      .fontSize(14).fontColor(star <= review.rating ? '#FF9800' : '#CCCCCC')
                  })
                  Text(this.formatDate(review.created_at)).fontSize(11).fontColor('#999999').margin({ left: 8 })
                }.margin({ top: 2 })
              } else {
                Text(this.formatDate(review.created_at)).fontSize(11).fontColor('#999999').margin({ top: 2 })
              }
            }.alignItems(HorizontalAlign.Start).margin({ left: 10 }).layoutWeight(1)

            // 操作按钮
            if (this.isLoggedIn) {
              Row() {
                if (this.isAuthor(review.user_id)) {
                  Text('编辑').fontSize(12).fontColor('#2196F3').margin({ right: 12 })
                    .onClick(() => this.startEdit(review))
                  Text('删除').fontSize(12).fontColor('#FF5252').margin({ right: 12 })
                    .onClick(() => this.deleteReview(review.id))
                } else if (this.isAdmin()) {
                  Text('删除').fontSize(12).fontColor('#FF5252').margin({ right: 12 })
                    .onClick(() => this.deleteReview(review.id))
                }
                if (!isReply) {
                  Text('回复').fontSize(12).fontColor('#4CAF50')
                    .onClick(() => this.startReply(review.id))
                }
              }
            }
          }.width('100%')

          Text(review.content).fontSize(isReply ? 13 : 14).fontColor('#333333').width('100%').margin({ top: 8 })

          if (review.is_filtered) {
            Text('⚠️ 该评论包含敏感词已被自动过滤').fontSize(11).fontColor('#FF9800').margin({ top: 4 })
          }

          // 回复输入框
          if (this.replyingTo === review.id) {
            Column() {
              TextInput({ text: this.replyContent, placeholder: `回复 ${review.user_name}...` })
                .width('100%').height(60).borderRadius(8).backgroundColor('#F5F5F5')
                .onChange((value: string) => { this.replyContent = value; })
              Row() {
                Button('取消').fontSize(12).height(32).backgroundColor('#EEEEEE').fontColor('#666666')
                  .onClick(() => { this.replyingTo = 0; })
                Button('回复').fontSize(12).height(32).margin({ left: 8 })
                  .onClick(() => { this.submitReply(review.id); })
              }.margin({ top: 8 })
            }.width('100%').margin({ top: 8 }).padding(12).backgroundColor('#F5F5F5').borderRadius(8)
          }

          // 子回复列表
          if (review.replies && review.replies.length > 0) {
            Column() {
              ForEach(review.replies, (reply: ReviewItem) => {
                this.ReviewItemView(reply, true)
              })
            }.width('100%').margin({ left: 20, top: 8 })
          }
        }.width('100%').padding(12).backgroundColor('#FFFFFF').borderRadius(8)
          .shadow({ radius: 2, color: '#1A000000', offsetY: 1 })
      }
    }.width('100%').margin({ bottom: 8 })
  }

  @Builder InfoRow(label: string, value: string) {
    Row() {
      Text(label).fontSize(14).fontColor('#999999').width(80)
      Text(value).fontSize(14).fontColor('#333333').layoutWeight(1)
    }.width('100%').padding({ top: 8, bottom: 8 })
  }
}
