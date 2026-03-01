# FrogToken 🐸

一个基于 Foundry 框架和 OpenZeppelin 的 ERC20 代币项目，包含代币预售功能。

## 项目概述

- **代币名称**: FrogToken
- **代币符号**: FROG
- **总供应量**: 1,000,000,000 FROG (10亿)
- **小数位**: 18

### 预售参数

- **兑换率**: 1 ETH = 1,000,000 FROG
- **软顶**: 10 ETH
- **硬顶**: 100 ETH
- **最小购买**: 0.1 ETH
- **最大购买**: 10 ETH/地址

## 合约架构

### FrogToken.sol
标准的 ERC20 代币合约，包含以下功能：
- ERC20 标准功能（转账、批准等）
- 可销毁代币 (Burnable)
- 所有权管理 (Ownable)
- 批量转账功能
- 所有者可以铸造新代币

### FrogPresale.sol
代币预售合约，包含以下功能：
- ETH 购买 FROG 代币
- 软顶/硬顶机制
- 退款机制（未达软顶时）
- 代币领取（达到软顶后）
- 紧急暂停功能
- 所有者提现功能

## 技术栈

- **框架**: Foundry
- **语言**: Solidity ^0.8.19
- **库**: OpenZeppelin Contracts v4.9.3
- **测试**: Forge Standard Library

## 安装与设置

### 前提条件

- [Foundry](https://book.getfoundry.sh/getting-started/installation.html)
- Git

### 安装步骤

1. 克隆仓库:
```bash
git clone https://github.com/YOUR_USERNAME/frogtoken.git
cd frogtoken
```

2. 安装依赖:
```bash
forge install
```

## 使用指南

### 编译合约

```bash
forge build
```

### 运行测试

```bash
# 运行所有测试
forge test

# 运行带详细输出的测试
forge test -vv

# 运行特定测试
forge test --match-test test_BuyTokens
```

### 本地部署测试

1. 启动本地 Anvil 链:
```bash
anvil
```

2. 部署合约:
```bash
# 部署代币
forge script script/DeployFrog.s.sol:DeployFrogToken \
    --rpc-url http://localhost:8545 \
    --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 \
    --broadcast

# 部署预售合约（使用部署的代币地址）
forge script script/DeployFrog.s.sol:DeployFrogPresale \
    --rpc-url http://localhost:8545 \
    --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 \
    --broadcast
```

### 测试网部署

以 Sepolia 为例:

```bash
# 设置环境变量
export SEPOLIA_RPC_URL=https://sepolia.infura.io/v3/YOUR_INFURA_KEY
export PRIVATE_KEY=your_private_key

# 部署
forge script script/DeployFrog.s.sol:DeployAll \
    --rpc-url $SEPOLIA_RPC_URL \
    --private-key $PRIVATE_KEY \
    --broadcast \
    --verify \
    --etherscan-api-key $ETHERSCAN_API_KEY
```

## 合约交互示例

### 购买代币

```bash
# 发送 ETH 到预售合约地址
cast send <PRESALE_CONTRACT_ADDRESS> \
    --value 1ether \
    --rpc-url http://localhost:8545 \
    --private-key <YOUR_PRIVATE_KEY>
```

### 查询余额

```bash
# 查询 ETH 余额
cast balance <PRESALE_CONTRACT_ADDRESS> --rpc-url http://localhost:8545

# 查询 FROG 代币余额
cast call <TOKEN_CONTRACT_ADDRESS> \
    "balanceOf(address)(uint256)" \
    <YOUR_ADDRESS> \
    --rpc-url http://localhost:8545
```

### 领取代币（预售结束后）

```bash
cast send <PRESALE_CONTRACT_ADDRESS> \
    "claimTokens()" \
    --rpc-url http://localhost:8545 \
    --private-key <YOUR_PRIVATE_KEY>
```

## 测试覆盖

项目包含全面的测试套件，涵盖:

- **代币功能测试**: 转账、销毁、批量转账、铸造
- **预售功能测试**: 购买、领取、退款
- **边界条件测试**: 时间限制、购买限制、软/硬顶
- **安全测试**: 重入保护、权限控制、暂停功能
- **部署验证测试**: 构造函数参数验证

运行测试:
```bash
forge test -vv
```

## 安全特性

- ✅ 使用 OpenZeppelin 标准库
- ✅ ReentrancyGuard 保护
- ✅ Pausable 紧急暂停
- ✅ 输入参数验证
- ✅ 访问控制 (Ownable)
- ✅ Checks-Effects-Interactions 模式
- ✅ 自定义错误消息 (Custom Errors)

## 项目结构

```
frogtoken/
├── src/
│   ├── FrogToken.sol      # ERC20 代币合约
│   └── FrogPresale.sol    # 预售合约
├── test/
│   └── FrogToken.t.sol    # 测试文件
├── script/
│   └── DeployFrog.s.sol   # 部署脚本
├── lib/
│   ├── forge-std/         # Foundry 标准库
│   └── openzeppelin-contracts/  # OpenZeppelin 合约
├── foundry.toml           # Foundry 配置
└── README.md             # 本文件
```

## 许可证

MIT License - 详见 [LICENSE](LICENSE) 文件

## 贡献

欢迎提交 Issue 和 Pull Request!

## 免责声明

本项目仅供学习和研究使用。在部署到主网之前，请进行充分的安全审计。作者不对任何使用本代码造成的损失负责。
