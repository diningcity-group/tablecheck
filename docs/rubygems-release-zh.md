# RubyGems 手动发布流程

这个项目当前采用手动发布到 RubyGems 的方式，不依赖 GitHub 自动发布。

## 1. 首次发布前准备

先登录 RubyGems：

```bash
gem signin
```

按提示输入：

- RubyGems 用户名
- RubyGems 密码
- `API Key name`

`API Key name` 只是这台机器的凭证名字，建议填一个容易识别的值，例如：

```text
rushboy-macbook
```

如果看到：

```text
Do you want to customise scopes? [yN]
```

直接输入 `N` 或直接回车即可。

登录成功后，RubyGems 会在本机写入凭证，后续就可以直接发布。

## 2. 每次发布的步骤

### Step 1: 修改版本号

编辑文件：

- `lib/tablecheck/version.rb`

例如：

```ruby
module Tablecheck
  VERSION = "0.1.1"
end
```

每次发布都必须使用一个新的版本号，不能重复。

### Step 2: 安装依赖

```bash
bundle install
```

### Step 3: 运行测试

```bash
bundle exec rake
```

确认测试通过后再继续发布。

### Step 4: 构建 gem 包

```bash
bundle exec rake build
```

构建成功后，会在 `pkg/` 目录下生成类似这样的文件：

```text
pkg/tablecheck-0.1.1.gem
```

也可以直接用：

```bash
gem build tablecheck.gemspec
```

这条命令构建成功后，通常会在项目根目录下生成类似这样的文件：

```text
tablecheck-0.1.1.gem
```

但推荐统一使用 `bundle exec rake build`。

### Step 5: 发布到 RubyGems

```bash
gem push pkg/tablecheck-0.1.1.gem
```

注意把文件名里的版本号替换成你当前实际构建出来的版本。

### Step 6: 发布后检查

发布完成后，去 RubyGems 网站确认新版本已经出现。

也可以本地测试安装：

```bash
gem install tablecheck -v 0.1.1
```

### Step 7: 提交 Git 代码

发布成功后，再把这次版本变更提交到 Git：

```bash
git add lib/tablecheck/version.rb
git commit -m "chore: release v0.1.1"
```

### Step 8: 打 Tag

推荐给每次发布打一个 Git tag，让 GitHub 里的代码版本和 RubyGems 版本一一对应。

例如发布 `0.1.1` 时：

```bash
git tag -a v0.1.1 -m "Release v0.1.1"
```

这条命令的含义是：

- `git tag`: 创建 tag
- `-a`: 创建一个正式的 annotated tag
- `v0.1.1`: tag 名称
- `-m "Release v0.1.1"`: 给这个 tag 添加说明文字

建议约定：

- gem 版本写成 `0.1.1`
- git tag 写成 `v0.1.1`

这样比较清楚，也符合常见习惯。

### Step 9: 推送到 GitHub

完成提交和打 tag 后，再推送到 GitHub：

```bash
git push origin main
git push origin v0.1.1
```

这里要推两次，是因为：

- `main` 是分支
- `v0.1.1` 是 tag

它们在 Git 里是两种不同的引用。`git push origin main` 只会推分支，不会顺便把新建的 tag 一起推上去。

如果只 push `main`，GitHub 会拿到代码，但看不到 `v0.1.1` 这个版本标记。

## 3. 推荐的完整顺序

推荐每次按下面顺序操作：

```bash
bundle install
bundle exec rake
bundle exec rake build
gem push pkg/tablecheck-x.y.z.gem
git add lib/tablecheck/version.rb
git commit -m "chore: release vX.Y.Z"
git tag -a vX.Y.Z -m "Release vX.Y.Z"
git push origin main
git push origin vX.Y.Z
```

更完整一点的人工操作顺序是：

1. 修改 `lib/tablecheck/version.rb`
2. 运行 `bundle exec rake`
3. 运行 `bundle exec rake build`
4. 运行 `gem push pkg/tablecheck-x.y.z.gem`
5. 去 RubyGems 网站确认发布成功
6. 提交 Git 代码
7. 打 tag
8. 推送 `main`
9. 推送 tag

## 4. 注意事项

- 不要重复发布同一个版本号。
- 这个项目不需要提交 `Gemfile.lock`。
- 当前仓库没有配置自动发布到 RubyGems。
- 如果 RubyGems 凭证失效，可以重新执行 `gem signin`。
- 如果 tag 打错了，可以用 `git tag -d vX.Y.Z` 删除本地 tag；如果已经推到远程，还需要删除远程 tag。
