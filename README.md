# Stream: Automated STX Payment System

## Description
Stream is a smart contract that creates an automated payment system on the Stacks blockchain. Think of it like setting up automatic salary payments or subscription services, you lock up STX tokens upfront, and they automatically flow to someone else over time, block by block.

## What It Does
- **Lock & Stream**: Deposit STX tokens that get paid out automatically over time
- **Block-by-Block Payments**: Recipients earn money every block until the stream ends
- **Flexible Withdrawals**: Recipients can withdraw their earned money anytime
- **Refund System**: Senders get back any unused tokens after streams end
- **Stream Management**: Both parties can agree to modify payment terms

## Key Features

### Payment Streams
Create automated payment schedules where money flows from sender to recipient over a specified time period.

### Smart Escrow
Your STX tokens are safely held by the contract and released according to the agreed schedule.

### Real-Time Earnings
Recipients earn tokens continuously as blocks are mined, not just at the end.

### Mutual Control
Both sender and recipient must agree (with signatures) to change stream terms.

### Balance Tracking
Check how much you can withdraw or refund at any time.

## How It Works
1. **Create Stream**: Sender deposits STX and sets payment rate per block
2. **Automatic Flow**: Money flows to recipient based on blocks that pass
3. **Withdraw Anytime**: Recipient can claim earned tokens whenever they want
4. **Stream Ends**: When time runs out, sender can reclaim any leftover tokens

## Use Cases
- **Salary Payments**: Employers can set up continuous salary streams
- **Subscription Services**: Automatic recurring payments for services
- **Freelancer Payments**: Pay contractors over project duration
- **Allowances**: Parents can create allowance streams for children
- **Investment payouts**: Release investment funds gradually over time

## Contract Functions
- `stream-to`: Create a new payment stream
- `withdraw`: Recipients collect their earned tokens
- `refund`: Senders reclaim unused tokens after stream ends
- `refuel`: Add more tokens to existing streams
- `update-details`: Modify stream terms (requires both parties' agreement)
- `balance-of`: Check available balance for any party

## Testing & Development
1. Install Clarinet from https://github.com/hirosystems/clarinet/releases
2. Create a new project: `clarinet new stream`
3. Copy the contract file from this repository to the `stream/contracts` folder
4. Validate contracts: `clarinet check`
5. Run tests: `clarinet test`

## Debugging Notes
Fixed a test issue in stream.test.ts where withdraw expected 3 STX but got 4 due to block counting (stacks-block-height = 4 at execution)

---

**Author**: Based on LearnWeb3, enhanced by Timothy Terse Chimbiv for Stacks Ascent program  
**Version**: 3.0