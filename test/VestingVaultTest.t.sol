// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {VestingAirdropVault} from "src/VestingAirdropVault.sol";
import {VestingToken} from "src/VestingToken.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {DeployVestingAirdrop} from "script/target/DeployVestTokenAirdrop.s.sol";

contract VestingVaultTest is Test {
    VestingAirdropVault public vault;
    VestingToken public vestingToken;
    DeployVestingAirdrop public deployAirdrop;
    address owner = 0x186F5eDE112307ec5fD1c06F70B54108dF684dC4;
    address user1 = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address user2 = 0x70997970C51812dc3A010C7d01b50e0d17dc79C8;  
    address user3 = 0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC;
    address user4 = 0x90F79bf6EB2c4f870365E785982E1f101E93b906;
    address user5 = 0x15d34AAf54267DB7D7c367839AAf71A00a2C6A65;
    uint256 user1Pk = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
    uint256 allocation = 100e18;
    bytes32 public ROOT = 0x9364b8c89eafa937d96eb92d7712ce13daf3ac077abcb31e778a9d9459ad504f;

    function setUp() public {
        vm.startPrank(owner);
        vestingToken = new VestingToken(owner);
        vault = new VestingAirdropVault(
        IERC20(vestingToken),
        bytes32(0),
        owner
        );

        vestingToken.transferOwnership(address(vault));
        vm.stopPrank(); 
        vm.prank(address(vault));
        vestingToken.mint(address(vault), 1000e18);


        vm.deal(owner, 10 ether);
    }

    /*//////////////////////////////////////////////////////////////
                              HELPERS
    //////////////////////////////////////////////////////////////*/

    function _signClaim(
        address claimant,
        uint256 amount,
        uint256 nonce
    ) internal view returns (uint8 v, bytes32 r, bytes32 s) {
        bytes32 digest = vault.getMessageHash(claimant, amount, nonce);
        return vm.sign(user1Pk, digest);
    }

    function _addPublicUser() internal {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);
        vm.stopPrank();
    }

    function _emptyProof() internal pure returns (bytes32[] memory) {
        return new bytes32[](0);
    }


    /*//////////////////////////////////////////////////////////////
                         DEPLOYMENT TESTS
    //////////////////////////////////////////////////////////////*/

    function testIntialState() public {
        assertEq(address(vault.token()), address(vestingToken));
        assertEq(vault.owner(), owner);
        assertEq(vault.merkleRoot(), bytes32(0));
        assertGt(vault.TGE(), 0);
    }

    /*//////////////////////////////////////////////////////////////
                    ACCESS CONTROL TESTS
    //////////////////////////////////////////////////////////////*/

    function test_onlyOwnerCanAddUser() public {
        vm.prank(user1);
        vm.expectRevert();
        vault.addUser(user1, VestingAirdropVault.Role.Public);
    }

    function test_ownerCanAddUser() public {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);
    }

    function testAddUser() public {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);

        (uint256 start,,) = vault.schedules(user1);

        assertEq(start, vault.TGE());
    }

    function testCannotAddUserTwice() public {
        vm.startPrank(owner);

        vault.addUser(user1, VestingAirdropVault.Role.Public);

        vm.expectRevert();
        vault.addUser(user1, VestingAirdropVault.Role.Public);

        vm.stopPrank();
    }

    function testVestingBeforeCliff() public {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);

        uint256 claimable = vault.getClaimableAmount(user1, allocation);

        assertEq(claimable, 0);
    }

    /*//////////////////////////////////////////////////////////////
                    USER REGISTRATION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_userScheduleIsStored() public {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);

        (uint256 start,,) = vault.schedules(user1);
        assertEq(start, vault.TGE());
    }

    function test_userHasCorrectCliff() public {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);

        (, uint256 cliff,) = vault.schedules(user1);
        assertEq(cliff, 7 days);
    }

    function test_userHasCorrectDuration() public {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);

        (,, uint256 duration) = vault.schedules(user1);
        assertEq(duration, 180 days);
    }

    /*//////////////////////////////////////////////////////////////
                    TEAM REGISTRATION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_teamScheduleIsStored() public {
        vm.prank(owner);
        vault.addUser(user2, VestingAirdropVault.Role.Team);

        (uint256 start,,) = vault.schedules(user2);
        assertEq(start, vault.TGE() + 30 days);
    }

    function test_teamHasCorrectCliff() public {
        vm.prank(owner);
        vault.addUser(user2, VestingAirdropVault.Role.Team);

        (, uint256 cliff,) = vault.schedules(user2);
        assertEq(cliff, 180 days);
    }

    function test_teamHasCorrectDuration() public {
        vm.prank(owner);
        vault.addUser(user2, VestingAirdropVault.Role.Team);

        (,, uint256 duration) = vault.schedules(user2);
        assertEq(duration, 730 days);
    }

    /*//////////////////////////////////////////////////////////////
                    ADVISOR REGISTRATION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_advisorScheduleIsStored() public {
        vm.prank(owner);
        vault.addUser(user3, VestingAirdropVault.Role.Advisor);

        (uint256 start,,) = vault.schedules(user3);
        assertEq(start, vault.TGE() + 30 days);
    }

    function test_advisorHasCorrectCliff() public {
        vm.prank(owner);
        vault.addUser(user3, VestingAirdropVault.Role.Advisor);

        (, uint256 cliff,) = vault.schedules(user3);
        assertEq(cliff, 90 days);
    }

    function test_advisorHasCorrectDuration() public {
        vm.prank(owner);
        vault.addUser(user3, VestingAirdropVault.Role.Advisor);

        (,, uint256 duration) = vault.schedules(user3);
        assertEq(duration, 365 days);
    }

    /*//////////////////////////////////////////////////////////////
                    OWNER REGISTRATION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_ownerScheduleIsStored() public {
        vm.prank(owner);
        vault.addUser(owner, VestingAirdropVault.Role.Owner);

        (uint256 start,,) = vault.schedules(owner);
        assertEq(start, vault.TGE());
    }

    function test_ownerHasCorrectCliff() public {
        vm.prank(owner);
        vault.addUser(owner, VestingAirdropVault.Role.Owner);

        (, uint256 cliff,) = vault.schedules(owner);
        assertEq(cliff, 0);
    }

    function test_ownerHasCorrectDuration() public {
        vm.prank(owner);
        vault.addUser(owner, VestingAirdropVault.Role.Owner);

        (,, uint256 duration) = vault.schedules(owner);
        assertEq(duration, 0);
    }

    /*//////////////////////////////////////////////////////////////
                        VESTING LOGIC TESTS
    //////////////////////////////////////////////////////////////*/

    function test_vestedAmountIsZeroBeforeCliff() public {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);
        uint256 vested = vault.getVestedAmount(user1, allocation);
        assertEq(vested, 0);
    }

    function test_vestedAmountIncreasesOverTime() public {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);

        vm.warp(block.timestamp + 30 days);
        uint256 expectedVested = (allocation * 23 days) / 180 days;
        uint256 vested = vault.getVestedAmount(user1, allocation);

        assertEq(vested, expectedVested);
    }

    function test_fullVestingAfterDuration() public {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);

        vm.warp(block.timestamp + 365 days);
        uint256 vested = vault.getVestedAmount(user1, allocation);

        assertEq(vested, allocation);
    }

    function test_teamVestedAmountIsZeroBeforeCliff() public {
        vm.prank(owner);
        vault.addUser(user2, VestingAirdropVault.Role.Team);
        uint256 vested = vault.getVestedAmount(user2, allocation);
        assertEq(vested, 0);
    }

    function test_teamVestedAmountIncreasesOverTime() public {
        vm.prank(owner);
        vault.addUser(user2, VestingAirdropVault.Role.Team);

        vm.warp(block.timestamp + 400 days);
        uint256 expectedVested = (allocation * 190 days) / 730 days;
        uint256 vested = vault.getVestedAmount(user2, allocation);
        assertEq(vested, expectedVested);
    }

    function test_teamFullVestingAfterDuration() public {
        vm.prank(owner);
        vault.addUser(user2, VestingAirdropVault.Role.Team);

        vm.warp(block.timestamp + 30 days + 180 days + 730 days);
        uint256 vested = vault.getVestedAmount(user2, allocation);
        assertEq(vested, allocation);
    }

    function test_advisorVestedAmountIsZeroBeforeCliff() public {
        vm.prank(owner);
        vault.addUser(user3, VestingAirdropVault.Role.Advisor);
        uint256 vested = vault.getVestedAmount(user3, allocation);
        assertEq(vested, 0);
    }

    function test_advisorVestedAmountIncreasesOverTime() public {
        vm.prank(owner);
        vault.addUser(user3, VestingAirdropVault.Role.Advisor);

        vm.warp(block.timestamp + 200 days);
        uint256 expectedVested = (allocation * 80 days) / 365 days;
        uint256 vested = vault.getVestedAmount(user3, allocation);

        assertEq(vested, expectedVested);
    }

    function test_advisorFullVestingAfterDuration() public {
        vm.prank(owner);
        vault.addUser(user3, VestingAirdropVault.Role.Advisor);

        vm.warp(block.timestamp + 30 days + 90 days + 365 days);
        uint256 vested = vault.getVestedAmount(user3, allocation);

        assertEq(vested, allocation);
    }

    function test_ownerVestedAmountIsFullyVestedImmediately() public {
        vm.prank(owner);
        vault.addUser(owner, VestingAirdropVault.Role.Owner);
        uint256 vested = vault.getVestedAmount(owner, allocation);
        assertEq(vested, allocation);
    }

    function test__vestedAmountWhenElaspedExceedsDuration() public {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);

        vm.warp(block.timestamp + 400 days);
        uint256 vested = vault.getVestedAmount(user1, allocation);

        assertEq(vested, allocation);
    }

    /*//////////////////////////////////////////////////////////////
                    CLAIM LOGIC TESTS
    //////////////////////////////////////////////////////////////*/

    function test_claimableIsZeroInitially() public {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);

        uint256 claimable = vault.getClaimableAmount(user1, allocation);
        assertEq(claimable, 0);
    }

    function test_userCanClaimAfterCliff() public {
        // register user
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);

        // move time past cliff
        vm.warp(vault.TGE() + 7 days + 30 days);

        // prepare signature
        (uint8 v, bytes32 r, bytes32 s) =
            _signClaim(user1, allocation, vault.nonces(user1));

        // empty proof (single-leaf tree)
        bytes32;

        uint256 balanceBefore = vestingToken.balanceOf(user1);
        assertEq(balanceBefore, 0);

        // claim
        vm.prank(user1);
        vault.claim(user1, allocation, _emptyProof(), v, r, s);

        uint256 balanceAfter = vestingToken.balanceOf(user1);
        uint256 expectedClaimable = allocation * 30 days / 180 days;
        assertEq(balanceAfter, expectedClaimable);

        assertGt(balanceAfter, balanceBefore);
    }


    function test_claimReducesClaimableAmount() public {
        vm.prank(owner);
        vault.addUser(user1, VestingAirdropVault.Role.Public);

        vm.warp(block.timestamp + 7 days + 100 days);

        // prepare signature
        (uint8 v, bytes32 r, bytes32 s) =
            _signClaim(user1, allocation, vault.nonces(user1));

        vm.prank(user1);
        vault.claim(user1, allocation, _emptyProof(), v, r, s);
        uint256 claimable = vault.getClaimableAmount(user1, allocation); 
        uint256 expectedClaimable = 0; // user should have fully claimed their vested amount, so claimable should be 0
        assertEq(claimable, expectedClaimable);
    }








}