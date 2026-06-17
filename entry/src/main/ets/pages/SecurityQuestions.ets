import { router } from '@kit.ArkUI';
import { UserInfo } from '../model/DataModel';
import { ApiService } from '../service/ApiService';

// 预设问题列表
const PRESET_QUESTIONS: string[] = [
  '你的第一所学校名称是什么？',
  '你母亲的姓名是什么？',
  '你最喜欢的老师是谁？',
  '你出生的城市是哪里？',
  '你最好的朋友叫什么名字？',
  '你第一只宠物的名字是什么？',
  '你最喜欢的食物是什么？',
  '你高中班主任的姓名是什么？'
];

@Entry
@Component
struct SecurityQuestions {
  @State currentUser: UserInfo | null = null;
  @State isLoading: boolean = true;
  @State isSaving: boolean = false;
  @State successMsg: string = '';
  @State errorMsg: string = '';

  @State selectedQ1: number = 0;
  @State selectedQ2: number = 1;
  @State selectedQ3: number = 2;
  @State answer1: string = '';
  @State answer2: string = '';
  @State answer3: string = '';

  aboutToAppear(): void {
    const saved = AppStorage.get<string>('currentUser');
    if (saved) {
      this.currentUser = JSON.parse(saved) as UserInfo;
      this.loadExisting();
    }
  }

  private async loadExisting(): Promise<void> {
    if (!this.currentUser) return;
    this.isLoading = true;
    try {
      const check = await ApiService.checkHasQuestions(this.currentUser.student_id);
      if (check.code === 200 && check.data.hasQuestions) {
        const result = await ApiService.getSecurityQuestions(this.currentUser.student_id);
        if (result.code === 200) {
          const q1Idx = PRESET_QUESTIONS.indexOf(result.data.question1);
          const q2Idx = PRESET_QUESTIONS.indexOf(result.data.question2);
          const q3Idx = PRESET_QUESTIONS.indexOf(result.data.question3);
          if (q1Idx >= 0) { this.selectedQ1 = q1Idx; }
          if (q2Idx >= 0) { this.selectedQ2 = q2Idx; }
          if (q3Idx >= 0) { this.selectedQ3 = q3Idx; }
        }
      }
    } catch (e) { /* ignore */ }
    this.isLoading = false;
  }

  private async save(): Promise<void> {
    if (!this.currentUser) return;
    if (!this.answer1 || !this.answer2 || !this.answer3) {
      this.errorMsg = '请填写所有答案'; return;
    }
    if (this.selectedQ1 === this.selectedQ2 || this.selectedQ1 === this.selectedQ3 || this.selectedQ2 === this.selectedQ3) {
      this.errorMsg = '请选择三个不同的问题'; return;
    }

    this.isSaving = true;
    this.errorMsg = '';
    try {
      const result = await ApiService.setSecurityQuestions(
        PRESET_QUESTIONS[this.selectedQ1], this.answer1,
        PRESET_QUESTIONS[this.selectedQ2], this.answer2,
        PRESET_QUESTIONS[this.selectedQ3], this.answer3
      );
      if (result.code === 200) {
        this.successMsg = '保存成功！';
        setTimeout(() => { router.back(); }, 1500);
      } else {
        this.errorMsg = result.message || '保存失败';
      }
    } catch (e) {
      this.errorMsg = '网络错误';
    }
    this.isSaving = false;
  }

  build() {
    Column() {
      // 顶部
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor(['#FFFFFF'])
          .onClick(() => router.back())
        Text('安全问题设置').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').margin({ left: 8 })
        Blank()
      }.width('100%').height(50).padding({ left: 16, right: 16 })
        .linearGradient({ direction: GradientDirection.Right, colors: [['#2E7D32', 0.0], ['#4CAF50', 1.0]] })

      if (this.isLoading) {
        Column() { LoadingProgress().width(50).height(50) }.layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        Scroll() {
          Column() {
            Text('设置安全问题可用于找回密码')
              .fontSize(14).fontColor('#666666').width('100%').margin({ top: 16, bottom: 8 })

            Text('请牢记您的答案，找回密码时需要全部回答正确！')
              .fontSize(13).fontColor('#FF9800').width('100%').margin({ bottom: 16 })

            // 问题1
            this.QuestionBlock('问题一', this.selectedQ1, this.answer1,
              (idx: number) => { this.selectedQ1 = idx; },
              (val: string) => { this.answer1 = val; })

            // 问题2
            this.QuestionBlock('问题二', this.selectedQ2, this.answer2,
              (idx: number) => { this.selectedQ2 = idx; },
              (val: string) => { this.answer2 = val; })

            // 问题3
            this.QuestionBlock('问题三', this.selectedQ3, this.answer3,
              (idx: number) => { this.selectedQ3 = idx; },
              (val: string) => { this.answer3 = val; })

            if (this.errorMsg) {
              Text(this.errorMsg).fontSize(13).fontColor('#FF5252').margin({ top: 12 })
            }
            if (this.successMsg) {
              Text(this.successMsg).fontSize(13).fontColor('#4CAF50').margin({ top: 12 })
            }

            Button(this.isSaving ? '保存中...' : '保存设置')
              .width('100%').height(48).margin({ top: 24 }).fontSize(16).borderRadius(24)
              .enabled(!this.isSaving)
              .onClick(() => this.save())

          }.width('100%').padding({ left: 20, right: 20, bottom: 40 })
        }.layoutWeight(1)
      }
    }.width('100%').height('100%').backgroundColor('#F5F5F5')
  }

  @Builder QuestionBlock(label: string, selectedIndex: number, answer: string,
      onSelect: (idx: number) => void, onAnswer: (val: string) => void) {
    Column() {
      Text(label).fontSize(15).fontWeight(FontWeight.Bold).fontColor('#333333').width('100%').margin({ bottom: 8 })

      // 问题选择（用按钮组模拟下拉）
      Column() {
        ForEach(PRESET_QUESTIONS, (question: string, index?: number) => {
          Row() {
            Text(question).fontSize(14).fontColor(selectedIndex === index ? '#FFFFFF' : '#333333')
              .layoutWeight(1)
          }
          .width('100%').height(40).padding({ left: 12, right: 12 })
            .backgroundColor(selectedIndex === index ? '#4CAF50' : '#FFFFFF')
            .borderRadius(8).margin({ bottom: 4 })
            .onClick(() => { onSelect(index!); })
        })
      }.width('100%').margin({ bottom: 8 })

      // 答案输入
      TextInput({ text: answer, placeholder: '请输入答案' })
        .width('100%').height(44).borderRadius(8).backgroundColor('#FFFFFF')
        .onChange((value: string) => { onAnswer(value); })

    }.width('100%').padding(16).borderRadius(12).backgroundColor('#FFFFFF')
      .shadow({ radius: 4, color: '#1A000000', offsetY: 2 }).margin({ bottom: 16 })
  }
}
