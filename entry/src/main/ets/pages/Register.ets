import { router } from '@kit.ArkUI';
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
struct Register {
  @State currentStep: number = 1; // 1=基本信息, 2=安全问题
  @State name: string = '';
  @State studentId: string = '';
  @State password: string = '';
  @State confirmPassword: string = '';
  @State phone: string = '';
  @State errorMsg: string = '';
  @State successMsg: string = '';
  @State isRegistering: boolean = false;

  // 安全问题
  @State selectedQ1: number = 0;
  @State selectedQ2: number = 1;
  @State selectedQ3: number = 2;
  @State answer1: string = '';
  @State answer2: string = '';
  @State answer3: string = '';

  // 步骤1验证
  private validateStep1(): boolean {
    if (!this.name || !this.studentId || !this.password) {
      this.errorMsg = '请填写完整信息';
      return false;
    }
    if (this.password !== this.confirmPassword) {
      this.errorMsg = '两次密码不一致';
      return false;
    }
    if (this.password.length < 6) {
      this.errorMsg = '密码至少6位';
      return false;
    }
    this.errorMsg = '';
    return true;
  }

  // 步骤2验证
  private validateStep2(): boolean {
    if (!this.answer1 || !this.answer2 || !this.answer3) {
      this.errorMsg = '请填写所有安全问题的答案';
      return false;
    }
    if (this.selectedQ1 === this.selectedQ2 || this.selectedQ1 === this.selectedQ3 || this.selectedQ2 === this.selectedQ3) {
      this.errorMsg = '请选择三个不同的安全问题';
      return false;
    }
    this.errorMsg = '';
    return true;
  }

  // 下一步
  private nextStep(): void {
    if (this.validateStep1()) {
      this.currentStep = 2;
    }
  }

  // 执行注册
  private async doRegister(): Promise<void> {
    if (!this.validateStep2()) return;

    this.isRegistering = true;
    this.errorMsg = '';

    try {
      // 1. 先注册用户
      const result = await ApiService.register(this.name, this.studentId, this.password, this.phone);
      if (result.code === 200) {
        // 注册成功后自动登录以设置安全问题
        const loginResult = await ApiService.login(this.studentId, this.password);
        if (loginResult.code === 200) {
          // 设置安全问题
          const sqResult = await ApiService.setSecurityQuestions(
            PRESET_QUESTIONS[this.selectedQ1], this.answer1,
            PRESET_QUESTIONS[this.selectedQ2], this.answer2,
            PRESET_QUESTIONS[this.selectedQ3], this.answer3
          );
          if (sqResult.code === 200) {
            this.successMsg = '注册成功！即将跳转到登录...';
          } else {
            this.successMsg = '注册成功，安全问题设置失败，请稍后在个人中心设置';
          }
        } else {
          this.successMsg = '注册成功！请登录后在个人中心设置安全问题';
        }
        setTimeout(() => { router.back(); }, 2000);
      } else {
        this.errorMsg = result.message || '注册失败';
      }
    } catch (e) {
      this.errorMsg = '网络错误';
    }
    this.isRegistering = false;
  }

  build() {
    Column() {
      // 顶部
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor(['#333333'])
          .onClick(() => {
            if (this.currentStep > 1) {
              this.currentStep--;
              this.errorMsg = '';
            } else {
              router.back();
            }
          })
        Text('用户注册').fontSize(18).fontWeight(FontWeight.Bold).margin({ left: 8 })
        Blank()
      }.width('100%').height(50).padding({ left: 16, right: 16 }).backgroundColor('#FFFFFF')

      // 步骤指示器
      Row() {
        this.StepIndicator(1, '基本信息', this.currentStep >= 1)
        this.StepArrow()
        this.StepIndicator(2, '安全问题', this.currentStep >= 2)
      }.width('100%').padding({ left: 24, right: 24, top: 16, bottom: 8 })

      Scroll() {
        Column() {
          // 步骤1：基本信息
          if (this.currentStep === 1) {
            Column() {
              Text('📚').fontSize(48).margin({ top: 20 })
              Text('在线图书馆注册').fontSize(22).fontWeight(FontWeight.Bold).margin({ top: 12 })

              Column() {
                this.InputField('姓名', this.name, false, (v: string) => { this.name = v; })
                this.InputField('学号', this.studentId, false, (v: string) => { this.studentId = v; })
                this.InputField('密码', this.password, true, (v: string) => { this.password = v; })
                this.InputField('确认密码', this.confirmPassword, true, (v: string) => { this.confirmPassword = v; })
                this.InputField('手机号(选填)', this.phone, false, (v: string) => { this.phone = v; })
              }.width('100%').margin({ top: 30 })

              Button('下一步')
                .width('100%').height(48).margin({ top: 24 }).fontSize(16).borderRadius(24)
                .onClick(() => this.nextStep())

              Row() {
                Text('已有账号？').fontSize(14).fontColor('#666666')
                Text('去登录').fontSize(14).fontColor('#2196F3')
                  .onClick(() => router.back())
              }.margin({ top: 16 })
            }.width('100%')
          }

          // 步骤2：安全问题
          if (this.currentStep === 2) {
            Column() {
              Text('🔒').fontSize(48).margin({ top: 20 })
              Text('设置安全问题').fontSize(22).fontWeight(FontWeight.Bold).margin({ top: 12 })
              Text('用于找回密码，请牢记您的答案！').fontSize(14).fontColor('#666666').margin({ top: 8 })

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
                Text(this.errorMsg).fontSize(13).fontColor('#FF5252').margin({ top: 12 }).width('100%')
              }
              if (this.successMsg) {
                Text(this.successMsg).fontSize(13).fontColor('#4CAF50').margin({ top: 12 }).width('100%')
              }

              Button(this.isRegistering ? '注册中...' : '完成注册')
                .width('100%').height(48).margin({ top: 24 }).fontSize(16).borderRadius(24)
                .enabled(!this.isRegistering)
                .onClick(() => this.doRegister())

              Button('返回上一步')
                .width('100%').height(40).margin({ top: 8 }).fontSize(14)
                .backgroundColor('#EEEEEE').fontColor('#666666')
                .onClick(() => { this.currentStep = 1; this.errorMsg = ''; })
            }.width('100%')
          }
        }.width('100%').padding({ left: 24, right: 24, bottom: 40 })
      }.layoutWeight(1)
    }.width('100%').height('100%').backgroundColor('#F5F5F5')
  }

  @Builder StepIndicator(step: number, label: string, active: boolean) {
    Column() {
      Circle().width(28).height(28).fill(active ? '#2196F3' : '#DDDDDD')
      Text(step.toString()).fontSize(12).fontWeight(FontWeight.Bold).fontColor(active ? '#FFFFFF' : '#999999')
      Text(label).fontSize(11).fontColor(active ? '#333333' : '#999999').margin({ top: 4 })
    }.alignItems(HorizontalAlign.Center)
  }

  @Builder StepArrow() {
    Text('—').fontSize(14).fontColor('#CCCCCC').margin({ left: 8, right: 8, top: 8 })
  }

  @Builder InputField(label: string, value: string, isPassword: boolean, onChange: (v: string) => void) {
    Column() {
      Text(label).fontSize(13).fontColor('#666666').width('100%').margin({ bottom: 4 })
      TextInput({ text: value, placeholder: `请输入${label}` })
        .width('100%').height(44).borderRadius(8).backgroundColor('#FFFFFF')
        .type(isPassword ? InputType.Password : InputType.Normal)
        .onChange(onChange)
    }.width('100%').margin({ top: 14 })
  }

  @Builder QuestionBlock(label: string, selectedIndex: number, answer: string,
      onSelect: (idx: number) => void, onAnswer: (val: string) => void) {
    Column() {
      Text(label).fontSize(15).fontWeight(FontWeight.Bold).fontColor('#333333').width('100%').margin({ bottom: 8 })

      // 问题选择
      Column() {
        ForEach(PRESET_QUESTIONS, (question: string, index?: number) => {
          Row() {
            Text(question).fontSize(13).fontColor(selectedIndex === index ? '#FFFFFF' : '#333333').layoutWeight(1)
          }.width('100%').height(36).padding({ left: 12, right: 12 })
            .backgroundColor(selectedIndex === index ? '#2196F3' : '#FFFFFF')
            .borderRadius(6).margin({ bottom: 4 })
            .onClick(() => { onSelect(index!); })
        })
      }.width('100%').margin({ bottom: 8 })

      // 答案输入
      TextInput({ text: answer, placeholder: '请输入答案' })
        .width('100%').height(40).borderRadius(8).backgroundColor('#FFFFFF')
        .onChange(onAnswer)
    }.width('100%').padding(12).borderRadius(10).backgroundColor('#F5F5F5').margin({ top: 12 })
  }
}
