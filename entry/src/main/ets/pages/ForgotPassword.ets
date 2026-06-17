import { router } from '@kit.ArkUI';
import { ApiService } from '../service/ApiService';

@Entry
@Component
struct ForgotPassword {
  // Step: 0=输入学号, 1=回答问题, 2=设置新密码
  @State currentStep: number = 0;
  @State studentId: string = '';
  @State errorMsg: string = '';
  @State isLoading: boolean = false;

  // 安全问题
  @State question1: string = '';
  @State question2: string = '';
  @State question3: string = '';
  @State answer1: string = '';
  @State answer2: string = '';
  @State answer3: string = '';

  // 新密码
  @State newPassword: string = '';
  @State confirmPassword: string = '';
  @State successMsg: string = '';

  // Step 0: 检查学号
  private async checkStudentId(): Promise<void> {
    if (!this.studentId) {
      this.errorMsg = '请输入学号'; return;
    }
    this.isLoading = true;
    this.errorMsg = '';
    try {
      const check = await ApiService.checkHasQuestions(this.studentId);
      if (check.code !== 200 || !check.data.hasQuestions) {
        this.errorMsg = '该用户未设置安全问题，无法找回密码';
        this.isLoading = false;
        return;
      }
      const result = await ApiService.getSecurityQuestions(this.studentId);
      if (result.code === 200) {
        this.question1 = result.data.question1;
        this.question2 = result.data.question2;
        this.question3 = result.data.question3;
        this.currentStep = 1;
      } else {
        this.errorMsg = result.message || '获取安全问题失败';
      }
    } catch (e) {
      this.errorMsg = '网络错误';
    }
    this.isLoading = false;
  }

  // Step 1: 验证答案 → 进入 Step 2
  private verifyAnswers(): void {
    if (!this.answer1 || !this.answer2 || !this.answer3) {
      this.errorMsg = '请回答所有问题'; return;
    }
    this.errorMsg = '';
    this.currentStep = 2;
  }

  // Step 2: 重置密码
  private async doReset(): Promise<void> {
    if (!this.newPassword || !this.confirmPassword) {
      this.errorMsg = '请输入新密码'; return;
    }
    if (this.newPassword !== this.confirmPassword) {
      this.errorMsg = '两次密码不一致'; return;
    }
    if (this.newPassword.length < 6) {
      this.errorMsg = '密码至少6位'; return;
    }

    this.isLoading = true;
    this.errorMsg = '';
    try {
      const result = await ApiService.resetPassword(
        this.studentId, this.answer1, this.answer2, this.answer3, this.newPassword
      );
      if (result.code === 200) {
        this.successMsg = '密码重置成功！即将跳转到登录...';
        setTimeout(() => { router.back(); }, 2000);
      } else {
        this.errorMsg = result.message || '重置失败，答案可能不正确';
        // 答案错误回到 Step 1
        if (result.message && result.message.includes('答案')) {
          this.currentStep = 1;
        }
      }
    } catch (e) {
      this.errorMsg = '网络错误';
    }
    this.isLoading = false;
  }

  build() {
    Column() {
      // 顶部
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor(['#FFFFFF'])
          .onClick(() => {
            if (this.currentStep > 0 && !this.successMsg) {
              this.currentStep--;
              this.errorMsg = '';
            } else {
              router.back();
            }
          })
        Text('找回密码').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').margin({ left: 8 })
        Blank()
      }.width('100%').height(50).padding({ left: 16, right: 16 })
        .linearGradient({ direction: GradientDirection.Right, colors: [['#E65100', 0.0], ['#FF9800', 1.0]] })

      // 步骤指示器
      Row() {
        this.StepIndicator(1, '验证学号', this.currentStep >= 0)
        this.StepArrow()
        this.StepIndicator(2, '回答问题', this.currentStep >= 1)
        this.StepArrow()
        this.StepIndicator(3, '重置密码', this.currentStep >= 2)
      }.width('100%').padding({ left: 24, right: 24, top: 20, bottom: 10 })

      Scroll() {
        Column() {
          // Step 0: 输入学号
          if (this.currentStep === 0) {
            Column() {
              Text('📚').fontSize(48).margin({ top: 20 })
              Text('请输入您的学号').fontSize(16).fontColor('#666666').margin({ top: 16 })

              TextInput({ text: this.studentId, placeholder: '请输入学号' })
                .width('100%').height(48).borderRadius(8).backgroundColor('#FFFFFF')
                .margin({ top: 24 })
                .onChange((value: string) => { this.studentId = value; })

              Button(this.isLoading ? '查询中...' : '下一步')
                .width('100%').height(48).margin({ top: 20 }).fontSize(16).borderRadius(24)
                .enabled(!this.isLoading)
                .onClick(() => this.checkStudentId())
            }.width('100%').alignItems(HorizontalAlign.Center)
          }

          // Step 1: 回答问题
          if (this.currentStep === 1) {
            Column() {
              Text('请回答您设置的安全问题').fontSize(16).fontWeight(FontWeight.Bold)
                .fontColor('#333333').width('100%').margin({ top: 16, bottom: 16 })

              this.AnswerField('问题一', this.question1, this.answer1, (v: string) => { this.answer1 = v; })
              this.AnswerField('问题二', this.question2, this.answer2, (v: string) => { this.answer2 = v; })
              this.AnswerField('问题三', this.question3, this.answer3, (v: string) => { this.answer3 = v; })

              Button('验证答案')
                .width('100%').height(48).margin({ top: 20 }).fontSize(16).borderRadius(24)
                .onClick(() => this.verifyAnswers())
            }.width('100%')
          }

          // Step 2: 设置新密码
          if (this.currentStep === 2) {
            Column() {
              if (this.successMsg) {
                Column() {
                  Text('✅').fontSize(64)
                  Text(this.successMsg).fontSize(16).fontColor('#4CAF50').margin({ top: 16 })
                }.width('100%').alignItems(HorizontalAlign.Center).margin({ top: 40 })
              } else {
                Text('设置新密码').fontSize(16).fontWeight(FontWeight.Bold)
                  .fontColor('#333333').width('100%').margin({ top: 16, bottom: 16 })

                Column() {
                  Text('新密码').fontSize(13).fontColor('#666666').width('100%').margin({ bottom: 4 })
                  TextInput({ text: this.newPassword, placeholder: '请输入新密码（至少6位）' })
                    .width('100%').height(44).borderRadius(8).backgroundColor('#FFFFFF')
                    .type(InputType.Password)
                    .onChange((value: string) => { this.newPassword = value; })
                }.width('100%').margin({ top: 14 })

                Column() {
                  Text('确认密码').fontSize(13).fontColor('#666666').width('100%').margin({ bottom: 4 })
                  TextInput({ text: this.confirmPassword, placeholder: '请再次输入新密码' })
                    .width('100%').height(44).borderRadius(8).backgroundColor('#FFFFFF')
                    .type(InputType.Password)
                    .onChange((value: string) => { this.confirmPassword = value; })
                }.width('100%').margin({ top: 14 })

                Button(this.isLoading ? '重置中...' : '确认重置')
                  .width('100%').height(48).margin({ top: 24 }).fontSize(16).borderRadius(24)
                  .enabled(!this.isLoading)
                  .onClick(() => this.doReset())
              }
            }.width('100%')
          }

          // 错误提示
          if (this.errorMsg) {
            Text(this.errorMsg).fontSize(13).fontColor('#FF5252').margin({ top: 12 }).width('100%')
          }

        }.width('100%').padding({ left: 24, right: 24 })
      }.layoutWeight(1)
    }.width('100%').height('100%').backgroundColor('#F5F5F5')
  }

  @Builder StepIndicator(step: number, label: string, active: boolean) {
    Column() {
      Circle().width(28).height(28)
        .fill(active ? '#FF9800' : '#DDDDDD')
      Text(step.toString()).fontSize(12).fontWeight(FontWeight.Bold)
        .fontColor(active ? '#FFFFFF' : '#999999')
      Text(label).fontSize(11).fontColor(active ? '#333333' : '#999999').margin({ top: 4 })
    }.alignItems(HorizontalAlign.Center)
  }

  @Builder StepArrow() {
    Text('—').fontSize(14).fontColor('#CCCCCC').margin({ left: 8, right: 8, top: 8 })
  }

  @Builder AnswerField(label: string, question: string, answer: string, onChange: (v: string) => void) {
    Column() {
      Text(label).fontSize(12).fontColor('#999999').width('100%')
      Text(question).fontSize(15).fontWeight(FontWeight.Bold).fontColor('#333333')
        .width('100%').margin({ top: 4, bottom: 8 })
      TextInput({ text: answer, placeholder: '请输入答案' })
        .width('100%').height(44).borderRadius(8).backgroundColor('#FFFFFF')
        .onChange(onChange)
    }.width('100%').padding(14).borderRadius(10).backgroundColor('#FFFFFF')
      .shadow({ radius: 3, color: '#1A000000', offsetY: 1 }).margin({ bottom: 12 })
  }
}
