// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {
    IERC20,
    SafeERC20
} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {
    MerkleProof
} from "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {EIP712} from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

contract VestingAirdropVault is Ownable, Pausable, EIP712 {
    using SafeERC20 for IERC20;

    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/
    error Vault__InvalidProof();
    error Vault__InvalidSignature();
    error Vault__NothingToClaim();
    error Vault__ZeroAddress();
    error Vault__ClaimPeriodActive();
    error Vault__CannotRescueAirdropToken();
    error Vault__InvalidVestingDuration();
    error Vault__InvalidStartTime();

    /*//////////////////////////////////////////////////////////////
                            STATE VARIABLES
    //////////////////////////////////////////////////////////////*/
    IERC20 public immutable token;
    uint256 public claimDeadline;
    bytes32 public immutable merkleRoot;
    uint public immutable TGE; // Token Generation Event timestamp

    bytes32 private constant CLAIM_TYPEHASH =
        keccak256(
            "AirdropClaim(address user,uint256 allocation,uint256 nonce)"
        );

    mapping(address => uint256) public claimed;
    mapping(address => uint256) public nonces;
    mapping(address => VestingSchedule) public schedules;
    mapping(address => Role) public roles;

    struct AirdropClaim {
        address user;
        uint256 allocation;
        uint256 nonce;
    }

    struct VestingSchedule {
        uint256 startTime;
        uint256 cliffDuration;
        uint256 vestingDuration;
    }

    enum Role {
        Public,
        Team,
        Advisor,
        Owner
    }

    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/
    event Claimed(address indexed user, uint256 amount);
    event TokensRescued(address token, uint256 amount);
    event UserAdded(address indexed user, Role role);


    /*//////////////////////////////////////////////////////////////
                              CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/
    constructor(
        IERC20 _token,
        bytes32 _merkleRoot,
        address owner
    ) EIP712("VestingAirdropVault", "1") Ownable(owner) {
        if (address(_token) == address(0) || owner == address(0)) {
            revert Vault__ZeroAddress();
        }

        TGE = block.timestamp;
        token = _token;
        merkleRoot = _merkleRoot;
    }

    function addUser(address user, Role role) external onlyOwner {
        if (user == address(0)) {
            revert Vault__ZeroAddress();
        }
        if (schedules[user].startTime != 0) {
            revert Vault__InvalidStartTime();
        }
        roles[user] = role;

        if (role == Role.Team) {
            schedules[user] = VestingSchedule({
                startTime: TGE + 30 days,
                cliffDuration: 180 days,
                vestingDuration: 730 days
            });
        }

        else if (role == Role.Advisor) {
            schedules[user] = VestingSchedule({
                startTime: TGE + 30 days,
                cliffDuration: 90 days,
                vestingDuration: 365 days
            });
        }

        else if (role == Role.Public) {
            schedules[user] = VestingSchedule({
                startTime: TGE,
                cliffDuration: 7 days,
                vestingDuration: 180 days
            });
        }

        else if (role == Role.Owner) {
            schedules[user] = VestingSchedule({
                startTime: TGE,
                cliffDuration: 0,
                vestingDuration: 0
            });
        }

        emit UserAdded(user, role);
    }

    /*//////////////////////////////////////////////////////////////
                              CLAIM LOGIC
    //////////////////////////////////////////////////////////////*/

    function claim(
        address user,
        uint256 totalAllocation,
        bytes32[] calldata merkleProof,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external whenNotPaused {
        _verifyClaim(user, totalAllocation, merkleProof, v, r, s);

        uint256 claimable = _claimableAmount(user, totalAllocation);

        if (claimable == 0) {
            revert Vault__NothingToClaim();
        }
        nonces[user]++;

        claimed[user] += claimable;
        token.safeTransfer(user, claimable);

        emit Claimed(user, claimable);
    }

    /*//////////////////////////////////////////////////////////////
                         INTERNAL VERIFICATION
    //////////////////////////////////////////////////////////////*/
    function _verifyClaim(
        address user,
        uint256 allocation,
        bytes32[] calldata merkleProof,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) internal view {
        // Merkle verification
        bytes32 leaf = keccak256(
            bytes.concat(keccak256(abi.encode(user, allocation)))
        );
        if (merkleRoot != bytes32(0)) {
            if (!MerkleProof.verify(merkleProof, merkleRoot, leaf)) {
            revert Vault__InvalidProof();
            }
        }

        // Signature verification
        bytes32 digest = getMessageHash(user, allocation, nonces[user]);
        address signer = ECDSA.recover(digest, v, r, s);
        if (signer != user) {
            revert Vault__InvalidSignature();
        }
    }

    /*//////////////////////////////////////////////////////////////
                         VESTING CALCULATION
    //////////////////////////////////////////////////////////////*/

    function _vestedAmount(
        address user,
        uint256 totalAllocation
    ) internal view returns (uint256) {
        VestingSchedule memory schedule = schedules[user];
        
        if (schedule.startTime == 0) {
            return 0; // No schedule means no vesting
        }

        if (schedule.vestingDuration == 0) {
            if (block.timestamp >= schedule.startTime + schedule.cliffDuration) {
            return totalAllocation;
            }
            return 0;
        }

        if (block.timestamp < schedule.startTime + schedule.cliffDuration) {
            return 0;
        }

        uint256 elapsed = block.timestamp - (schedule.startTime + schedule.cliffDuration);
        if (elapsed >= schedule.vestingDuration) {
            return totalAllocation;
        }

        uint256 vested = (totalAllocation * elapsed) / schedule.vestingDuration;

        return vested;
    }

    function _claimableAmount (
        address user,
        uint256 totalAllocation
    ) internal view returns (uint256) {
        uint256 vested = _vestedAmount(user, totalAllocation);
        uint256 alreadyClaimed = claimed[user];

        if (vested <= alreadyClaimed) {
            return 0;
        }

        return vested - alreadyClaimed;
    }

    /*//////////////////////////////////////////////////////////////
                         PUBLIC VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /// @notice Get the claimable amount for a user
    /// @param user The address of the user
    /// @param totalAllocation The total allocation for the user
    /// @return The amount that can be claimed

    function getClaimableAmount(
        address user,
        uint256 totalAllocation
    ) external view returns (uint256) {
        return _claimableAmount(user, totalAllocation);
    }

    /// @notice Get the total vested amount for a user (including already claimed)
    /// @param user The address of the user
    /// @param totalAllocation The total allocation for the user
    /// @return The total vested amount

    function getVestedAmount(
        address user,
        uint256 totalAllocation
    ) external view returns (uint256) {
        return _vestedAmount(user, totalAllocation);
    }

    function getMessageHash(
        address user,
        uint256 allocation,
        uint256 nonce
    ) public view returns (bytes32) {
        return
            _hashTypedDataV4(
                keccak256(
                    abi.encode(
                        CLAIM_TYPEHASH,
                        AirdropClaim({
                            user: user,
                            allocation: allocation,
                            nonce: nonce
                        })
                    )
                )
            );
    }

    /*//////////////////////////////////////////////////////////////
                             ADMIN
    //////////////////////////////////////////////////////////////*/
    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }
    
    function setClaimDeadline(uint256 _deadline) external onlyOwner {
    claimDeadline = _deadline;
}

    function sweepUnclaimedTokens(address to) external onlyOwner {
        if (block.timestamp < claimDeadline) revert Vault__ClaimPeriodActive();
        if (to == address(0)) revert Vault__ZeroAddress();
        uint256 balance = token.balanceOf(address(this));
        if (balance == 0) revert Vault__NothingToClaim();
        token.safeTransfer(to, balance);
        emit TokensRescued(address(token), balance);
    }

    function rescueTokens(
        IERC20 rescueToken,
        address to,
        uint256 amount
    ) external onlyOwner {
        if (address(rescueToken) == address(token)) {
            revert Vault__CannotRescueAirdropToken();
        }
        rescueToken.safeTransfer(to, amount);
        emit TokensRescued(address(rescueToken), amount);
    }
}
