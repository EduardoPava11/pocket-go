"""KataGo's b18c384nbt network, written by hand from the layout of its checkpoint. The weights come from KataGo's own file: tools/kata_file.py.

Fixed to a full board (every point on the board), so the on-board mask is all ones and is left out.
The heads kept are the ones a study needs: the policy, win / loss / no result, the lead, the score,
and who owns each point. The intermediate head (a training aid) is not built.
"""
import math
import torch
import torch.nn as nn
import torch.nn.functional as F


def mish(x):
    return x * torch.tanh(F.softplus(x))


class Norm(nn.Module):
    """A 'norm' of this net is no norm: a gain, a fixed scale set by where it stands, and a bias."""
    def __init__(self, c, gamma=True, scale=None):
        super().__init__()
        self.beta = nn.Parameter(torch.zeros(1, c, 1, 1))
        self.gamma = nn.Parameter(torch.ones(1, c, 1, 1)) if gamma else None
        self.scale = scale

    def forward(self, x):
        g = self.gamma if self.gamma is not None else 1.0
        if self.scale is not None:
            g = g * self.scale
        return x * g + self.beta


def gpool(x, side):
    """Mean, mean scaled by the board's side, and max, over the board."""
    mean = x.mean(dim=(2, 3), keepdim=True)
    mx = x.amax(dim=(2, 3), keepdim=True)
    return torch.cat((mean, mean * ((side - 14.0) / 10.0), mx), dim=1)


def gpool_value(x, side):
    mean = x.mean(dim=(2, 3), keepdim=True)
    off = side - 14.0
    return torch.cat((mean, mean * (off / 10.0), mean * (off * off / 100.0 - 0.1)), dim=1)


class ConvPool(nn.Module):
    def __init__(self, c_in, c_out, c_g):
        super().__init__()
        self.conv1r = nn.Conv2d(c_in, c_out, 3, padding=1, bias=False)
        self.conv1g = nn.Conv2d(c_in, c_g, 3, padding=1, bias=False)
        self.normg = Norm(c_g)
        self.linear_g = nn.Linear(3 * c_g, c_out, bias=False)

    def forward(self, x, side):
        g = gpool(mish(self.normg(self.conv1g(x))), side).flatten(1)
        return self.conv1r(x) + self.linear_g(g)[:, :, None, None]


class NormActConv(nn.Module):
    def __init__(self, c_in, c_out, k, scale=None, c_g=None):
        super().__init__()
        self.norm = Norm(c_in, scale=scale)
        if c_g is not None:
            self.convpool = ConvPool(c_in, c_out, c_g)
            self.conv = None
            self.conv1x1 = None
        else:
            self.convpool = None
            self.conv = nn.Conv2d(c_in, c_out, k, padding=k // 2, bias=False)
            self.conv1x1 = nn.Conv2d(c_in, c_out, 1, bias=False) if k > 1 else None

    def forward(self, x, side):
        x = mish(self.norm(x))
        if self.convpool is not None:
            return self.convpool(x, side)
        if self.conv1x1 is not None:
            return self.conv(x) + self.conv1x1(x)
        return self.conv(x)


class ResBlock(nn.Module):
    def __init__(self, c, scale, c_g=None):
        super().__init__()
        c1 = c - c_g if c_g is not None else c
        self.normactconv1 = NormActConv(c, c1, 3, scale=scale, c_g=c_g)
        self.normactconv2 = NormActConv(c1, c, 3)

    def forward(self, x, side):
        return x + self.normactconv2(self.normactconv1(x, side), side)


class NestedBlock(nn.Module):
    def __init__(self, c, c_mid, scale, c_g=None, inner=2):
        super().__init__()
        self.normactconvp = NormActConv(c, c_mid, 1, scale=scale)
        self.blockstack = nn.ModuleList(
            ResBlock(c_mid, 1.0 / math.sqrt(i + 1.0), c_g if i == 0 else None) for i in range(inner))
        self.normactconvq = NormActConv(c_mid, c, 1, scale=1.0 / math.sqrt(inner + 1.0))

    def forward(self, x, side):
        out = self.normactconvp(x, side)
        for b in self.blockstack:
            out = b(out, side)
        return x + self.normactconvq(out, side)


class PolicyHead(nn.Module):
    def __init__(self, c, p1, g1, outs):
        super().__init__()
        self.conv1p = nn.Conv2d(c, p1, 1, bias=False)
        self.conv1g = nn.Conv2d(c, g1, 1, bias=False)
        self.biasg = Norm(g1, gamma=False)
        self.linear_g = nn.Linear(3 * g1, p1, bias=False)
        self.linear_pass = nn.Linear(3 * g1, outs, bias=False)
        self.bias2 = Norm(p1, gamma=False)
        self.conv2p = nn.Conv2d(p1, outs, 1, bias=False)

    def forward(self, x, side):
        g = gpool(mish(self.biasg(self.conv1g(x))), side).flatten(1)
        p = self.conv1p(x) + self.linear_g(g)[:, :, None, None]
        p = self.conv2p(mish(self.bias2(p)))
        return torch.cat((p.flatten(2), self.linear_pass(g)[:, :, None]), dim=2)   # N, outs, side*side + 1


class ValueHead(nn.Module):
    def __init__(self, c, v1, v2):
        super().__init__()
        self.conv1 = nn.Conv2d(c, v1, 1, bias=False)
        self.bias1 = Norm(v1, gamma=False)
        self.linear2 = nn.Linear(3 * v1, v2)
        self.linear_valuehead = nn.Linear(v2, 3)
        self.linear_miscvaluehead = nn.Linear(v2, 10)
        self.conv_ownership = nn.Conv2d(v1, 1, 1, bias=False)

    def forward(self, x, side):
        v1 = mish(self.bias1(self.conv1(x)))
        v2 = mish(self.linear2(gpool_value(v1, side).flatten(1)))
        return self.linear_valuehead(v2), self.linear_miscvaluehead(v2), self.conv_ownership(v1)


class KataNet(nn.Module):
    def __init__(self, cfg, side=19, gpool_blocks=None):
        super().__init__()
        self.side = float(side)
        c, mid, cg = cfg["trunk_num_channels"], cfg["mid_num_channels"], cfg["gpool_num_channels"]
        self.conv_spatial = nn.Conv2d(22, c, 3, padding=1, bias=False)
        self.linear_global = nn.Linear(19, c, bias=False)
        n = len(gpool_blocks)
        self.blocks = nn.ModuleList(
            NestedBlock(c, mid, 1.0 / math.sqrt(i + 1.0), cg if gpool_blocks[i] else None) for i in range(n))
        self.norm_trunkfinal = Norm(c, gamma=False, scale=1.0 / math.sqrt(n + 1.0))
        self.policy_head = PolicyHead(c, cfg["p1_num_channels"], cfg["g1_num_channels"], 6)
        self.value_head = ValueHead(c, cfg["v1_num_channels"], cfg["v2_size"])

    def trunk(self, spatial, glob):
        x = self.conv_spatial(spatial) + self.linear_global(glob)[:, :, None, None]
        for b in self.blocks:
            x = b(x, self.side)
        return mish(self.norm_trunkfinal(x))

    def forward(self, spatial, glob):
        """Returns, all from the side of the player to move: the policy's logits (all points and pass),
        win / loss / no result as probabilities, the lead in points, the score in points, ownership."""
        x = self.trunk(spatial, glob)
        p = self.policy_head(x, self.side)
        # KataGo reads its policy at the root as channel 0 leaned a fifth of the way toward channel 5
        # (its 'optimistic' policy): found by holding this file to KataGo's own numbers.
        policy = p[:, 0, :] + (p[:, 5, :] - p[:, 0, :]) * 0.2
        value, misc, own = self.value_head(x, self.side)
        return policy, torch.softmax(value, dim=1), misc[:, 2:3] * 20.0, misc[:, 0:1] * 20.0, torch.tanh(own).flatten(1)
