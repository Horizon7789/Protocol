// SPDX-License-Identifier: BlueOak-1.0.0
pragma solidity 0.8.28;

import "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import "../../interfaces/IAsset.sol";

/**
 * @title EvilCollateral
 * @notice PoC-only mock standing in for an attacker's own custom IAsset/ICollateral
 * implementation. Unlike every production collateral plugin in this repo, it performs
 * NO honesty checks of its own: price() and status() simply return whatever the
 * deployer (the attacker, as owner of their own malicious RToken instance) last set.
 *
 * This is deliberately NOT a variant of FiatCollateral/ATokenFiatCollateral: those
 * plugins' own peg-deviation logic would (correctly) flag a 1000x price spike as
 * IFFY/DISABLED, which is exactly the kind of self-defense a real attacker's custom
 * plugin would simply not implement. AssetRegistry.register() only requires
 * `status() == SOUND` at registration time and (when unset, as it is in this PoC's
 * fixture) never consults an AssetPluginRegistry at all -- so nothing stops a
 * contract this permissive from being registered and used as backup collateral.
 */
contract EvilCollateral is ICollateral {
    IERC20Metadata private immutable _erc20;
    uint8 private immutable _erc20Decimals;
    bytes32 private immutable _targetName;
    uint192 private _maxTradeVolume;

    uint192 private _low; // {UoA/tok}
    uint192 private _high; // {UoA/tok}
    CollateralStatus private _status;

    constructor(
        IERC20Metadata erc20_,
        bytes32 targetName_,
        uint192 maxTradeVolume_
    ) {
        _erc20 = erc20_;
        _erc20Decimals = erc20_.decimals();
        _targetName = targetName_;
        _maxTradeVolume = maxTradeVolume_;
        _status = CollateralStatus.SOUND;
        _low = 1e18; // starts priced at a believable $1
        _high = 1e18;
    }

    // === Attacker controls (test-only) ===

    /// The attacker calls this right before the auction to self-report an
    /// inflated price for their own backup token.
    function setPrice(uint192 low_, uint192 high_) external {
        _low = low_;
        _high = high_;
    }

    /// The attacker calls this to force the collateral's reported status,
    /// e.g. forcing SOUND regardless of price, or DISABLED to simulate the
    /// original basket collateral defaulting on command.
    function setStatus(CollateralStatus status_) external {
        _status = status_;
    }

    // === IAsset / ICollateral ===

    function refresh() external override {
        // Intentionally a no-op: an attacker's plugin need not run any real
        // default-detection logic at all. Status only changes via setStatus().
    }

    function price() external view override returns (uint192 low, uint192 high) {
        return (_low, _high);
    }

    function bal(address account) external view override returns (uint192) {
        return uint192((_erc20.balanceOf(account) * 1e18) / (10**_erc20Decimals));
    }

    function erc20() external view override returns (IERC20Metadata) {
        return _erc20;
    }

    function erc20Decimals() external view override returns (uint8) {
        return _erc20Decimals;
    }

    function isCollateral() external pure override returns (bool) {
        return true;
    }

    function maxTradeVolume() external view override returns (uint192) {
        return _maxTradeVolume;
    }

    function lastSave() external view override returns (uint48) {
        return uint48(block.timestamp);
    }

    function targetName() external view override returns (bytes32) {
        return _targetName;
    }

    function status() external view override returns (CollateralStatus) {
        return _status;
    }

    function refPerTok() external pure override returns (uint192) {
        return 1e18; // claims a flat 1:1 ref/tok, same self-reported dishonesty
    }

    function targetPerRef() external pure override returns (uint192) {
        return 1e18;
    }

    function savedPegPrice() external pure override returns (uint192) {
        return 1e18;
    }

    function claimRewards() external override {} // nothing to claim
}
