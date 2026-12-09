#!/usr/bin/env python3
"""
luau_check.py - static validation for PROJECT ECLIPSE (no Roblox / Luau runtime needed)

What it checks
  1. Full syntax parse of every .luau file (Lua 5.1 + the Luau extensions this
     project uses: compound assignment, continue, //, if-expressions,
     generalized iteration, backtick strings).
  2. Scope analysis: use of undefined variables (not local, not a known
     Roblox/Luau global) and accidental global assignments.
  3. require() paths resolve to real modules through the Rojo project layout.
  4. Members accessed on required modules exist (e.g. Kit.Button, Items.Get).
  5. Service / controller registry calls exist (S.WorldService.ResolvePosition,
     C.Effects.Shake, ctx.C.Store.Get ...).
  6. Remotes.Get("Name") uses a declared remote.
  7. string.format specifier count matches the argument count (when knowable).
  8. Attributes read with GetAttribute but never written anywhere (warning).

Usage:  python3 tools/luau_check.py [--warnings]
Exit code 0 when there are no errors.
"""

import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

GLOBALS = set("""
game workspace script shared plugin Instance Vector3 Vector2 Vector3int16 Vector2int16 CFrame Color3 ColorSequence ColorSequenceKeypoint
NumberSequence NumberSequenceKeypoint NumberRange UDim UDim2 Rect Ray RaycastParams OverlapParams TweenInfo Enum Random BrickColor
Region3 PhysicalProperties Axes Faces DateTime Font SharedTable task wait delay spawn tick time elapsedTime typeof require print warn
error assert pcall xpcall select type tostring tonumber pairs ipairs next rawget rawset rawequal rawlen setmetatable getmetatable
unpack table string math os debug coroutine utf8 bit32 buffer _G _VERSION gcinfo newproxy
""".split())

KEYWORDS = set("and break do else elseif end false for function if in local nil not or repeat return then true until while".split())


class LuauSyntaxError(Exception):
    pass


# ---------------------------------------------------------------------------
# Lexer
# ---------------------------------------------------------------------------
OPS = ["...", "//=", "..=", "==", "~=", "<=", ">=", "+=", "-=", "*=", "/=", "%=", "^=", "//", "..", "::", "->",
       "+", "-", "*", "/", "%", "^", "#", "<", ">", "=", "(", ")", "{", "}", "[", "]", ";", ":", ",", ".", "?", "&", "|"]


class Token:
    __slots__ = ("kind", "value", "line")

    def __init__(self, kind, value, line):
        self.kind = kind
        self.value = value
        self.line = line

    def __repr__(self):
        return f"{self.kind}:{self.value!r}@{self.line}"


def long_bracket(src, i):
    """If src[i:] starts a long bracket [==[ return (level, start of content) else None."""
    if src[i] != "[":
        return None
    j = i + 1
    level = 0
    while j < len(src) and src[j] == "=":
        level += 1
        j += 1
    if j < len(src) and src[j] == "[":
        return level, j + 1
    return None


def lex(src):
    tokens = []
    i = 0
    line = 1
    n = len(src)
    while i < n:
        c = src[i]
        if c == "\n":
            line += 1
            i += 1
            continue
        if c in " \t\r":
            i += 1
            continue
        if src.startswith("--", i):
            lb = long_bracket(src, i + 2) if i + 2 < n else None
            if lb:
                level, start = lb
                close = "]" + "=" * level + "]"
                end = src.find(close, start)
                if end < 0:
                    raise LuauSyntaxError(f"line {line}: unterminated long comment")
                line += src.count("\n", i, end)
                i = end + len(close)
            else:
                end = src.find("\n", i)
                i = n if end < 0 else end
            continue
        if c.isalpha() or c == "_":
            j = i
            while j < n and (src[j].isalnum() or src[j] == "_"):
                j += 1
            word = src[i:j]
            tokens.append(Token("kw" if word in KEYWORDS else "name", word, line))
            i = j
            continue
        if c.isdigit() or (c == "." and i + 1 < n and src[i + 1].isdigit()):
            m = re.match(r"0[xX][0-9a-fA-F_]+|0[bB][01_]+|(\d[\d_]*\.?[\d_]*|\.\d[\d_]*)([eE][+-]?\d+)?", src[i:])
            if not m:
                raise LuauSyntaxError(f"line {line}: bad number")
            tokens.append(Token("number", m.group(0), line))
            i += len(m.group(0))
            continue
        if c in "\"'":
            j = i + 1
            buf = []
            while True:
                if j >= n or src[j] == "\n":
                    raise LuauSyntaxError(f"line {line}: unterminated string")
                if src[j] == "\\":
                    if j + 1 < n and src[j + 1] == "\n":
                        line += 1
                    if j + 1 < n and src[j + 1] == "z":
                        j += 2
                        while j < n and src[j] in " \t\r\n":
                            if src[j] == "\n":
                                line += 1
                            j += 1
                        continue
                    buf.append(src[j:j + 2])
                    j += 2
                    continue
                if src[j] == c:
                    break
                buf.append(src[j])
                j += 1
            tokens.append(Token("string", "".join(buf), line))
            i = j + 1
            continue
        if c == "`":
            j = i + 1
            depth = 0
            while j < n:
                if src[j] == "\\":
                    j += 2
                    continue
                if src[j] == "{":
                    depth += 1
                elif src[j] == "}":
                    depth -= 1
                elif src[j] == "`" and depth == 0:
                    break
                if src[j] == "\n":
                    line += 1
                j += 1
            if j >= n:
                raise LuauSyntaxError(f"line {line}: unterminated interpolated string")
            tokens.append(Token("string", src[i + 1:j], line))
            i = j + 1
            continue
        if c == "[":
            lb = long_bracket(src, i)
            if lb:
                level, start = lb
                close = "]" + "=" * level + "]"
                end = src.find(close, start)
                if end < 0:
                    raise LuauSyntaxError(f"line {line}: unterminated long string")
                tokens.append(Token("string", src[start:end], line))
                line += src.count("\n", i, end)
                i = end + len(close)
                continue
        for op in OPS:
            if src.startswith(op, i):
                tokens.append(Token("op", op, line))
                i += len(op)
                break
        else:
            raise LuauSyntaxError(f"line {line}: unexpected character {c!r}")
    tokens.append(Token("eof", "<eof>", line))
    return tokens


# ---------------------------------------------------------------------------
# Parser with scope tracking
# ---------------------------------------------------------------------------
class Scope:
    def __init__(self, parent):
        self.parent = parent
        self.names = {}

    def find(self, name):
        s = self
        while s:
            if name in s.names:
                return s.names[name]
            s = s.parent
        return None


class Symbol:
    __slots__ = ("name", "line", "path", "used")

    def __init__(self, name, line):
        self.name = name
        self.line = line
        self.path = None  # instance path (list) if bound to an instance reference
        self.used = False


class Parser:
    BINARY = {
        "or": (1, 1), "and": (2, 2),
        "<": (3, 3), ">": (3, 3), "<=": (3, 3), ">=": (3, 3), "~=": (3, 3), "==": (3, 3),
        "..": (9, 8),
        "+": (10, 10), "-": (10, 10),
        "*": (11, 11), "/": (11, 11), "//": (11, 11), "%": (11, 11),
        "^": (14, 13),
    }
    UNARY_PRIORITY = 12

    def __init__(self, tokens, file_info):
        self.t = tokens
        self.i = 0
        self.info = file_info
        self.scope = Scope(None)
        self.undefined = []  # (name, line)
        self.global_assign = []
        self.chains = []  # (list of names, line) dotted access chains rooted at a name
        self.requires = []  # (local name or None, path list or None, raw text, line)
        self.remote_names = []  # (name, line)
        self.format_calls = []  # (fmt, nargs or None, line)
        self.attr_reads = []
        self.attr_writes = []
        self.top_level_exports = {}  # localname -> set(fields)
        self.returned_name = None
        self.module_locals = {}  # local name -> path (require target)
        self.depth = 0

    # -- token helpers --
    def peek(self, k=0):
        return self.t[self.i + k]

    def next(self):
        tok = self.t[self.i]
        self.i += 1
        return tok

    def check(self, value, kind=None):
        tok = self.peek()
        return tok.value == value and (kind is None or tok.kind == kind) and tok.kind != "string"

    def accept(self, value):
        if self.check(value):
            return self.next()
        return None

    def expect(self, value):
        tok = self.next()
        if tok.value != value or tok.kind == "string":
            raise LuauSyntaxError(f"line {tok.line}: expected '{value}' near '{tok.value}'")
        return tok

    def expect_name(self):
        tok = self.next()
        if tok.kind != "name":
            raise LuauSyntaxError(f"line {tok.line}: expected name near '{tok.value}'")
        return tok

    # -- scopes --
    def push(self):
        self.scope = Scope(self.scope)

    def pop(self):
        self.scope = self.scope.parent

    def declare(self, name, line, path=None):
        sym = Symbol(name, line)
        sym.path = path
        self.scope.names[name] = sym
        return sym

    def use(self, name, line):
        sym = self.scope.find(name)
        if sym:
            sym.used = True
            return sym
        if name not in GLOBALS:
            self.undefined.append((name, line))
        return None

    # -- grammar --
    def parse_chunk(self):
        self.block(top=True)
        if self.peek().kind != "eof":
            tok = self.peek()
            raise LuauSyntaxError(f"line {tok.line}: unexpected '{tok.value}'")

    def block_end(self):
        tok = self.peek()
        return tok.kind == "eof" or (tok.kind == "kw" and tok.value in ("end", "else", "elseif", "until"))

    def block(self, top=False):
        while not self.block_end():
            tok = self.peek()
            if tok.kind == "kw" and tok.value == "return":
                self.next()
                ret_line = tok.line
                if not self.block_end() and not self.check(";"):
                    exprs = self.explist()
                    if top and len(exprs) == 1 and exprs[0] and exprs[0][0] == "name":
                        self.returned_name = exprs[0][1]
                self.accept(";")
                if not self.block_end():
                    raise LuauSyntaxError(f"line {ret_line}: 'return' must be the last statement in a block")
                return
            self.statement(top)
            self.accept(";")

    def statement(self, top):
        tok = self.peek()
        if tok.kind == "kw":
            v = tok.value
            if v == "local":
                self.next()
                if self.accept("function"):
                    name = self.expect_name()
                    self.declare(name.value, name.line)
                    self.funcbody(name.line)
                    return
                names = []
                while True:
                    n = self.expect_name()
                    names.append(n)
                    if self.accept(":"):
                        self.skip_type()
                    if not self.accept(","):
                        break
                exprs = []
                if self.accept("="):
                    exprs = self.explist()
                for idx, n in enumerate(names):
                    path = None
                    expr = exprs[idx] if idx < len(exprs) else None
                    if expr and expr[0] == "path":
                        path = expr[1]
                    sym = self.declare(n.value, n.line, path)
                    if expr and expr[0] == "require":
                        self.module_locals[n.value] = expr[1]
                        sym.path = ("module", expr[1])
                    if top and expr and expr[0] == "table":
                        self.top_level_exports.setdefault(n.value, set()).update(expr[1])
                return
            if v == "function":
                self.next()
                first = self.expect_name()
                names = [first.value]
                self.use(first.value, first.line)
                method = False
                while self.check(".") or self.check(":"):
                    sep = self.next().value
                    names.append(self.expect_name().value)
                    if sep == ":":
                        method = True
                        break
                if len(names) >= 2:
                    self.top_level_exports.setdefault(names[0], set()).add(names[1])
                elif not self.scope.find(first.value):
                    self.global_assign.append((first.value, first.line))
                self.funcbody(first.line, method)
                return
            if v == "if":
                self.next()
                self.expr()
                self.expect("then")
                self.scoped_block()
                while self.accept("elseif"):
                    self.expr()
                    self.expect("then")
                    self.scoped_block()
                if self.accept("else"):
                    self.scoped_block()
                self.expect("end")
                return
            if v == "while":
                self.next()
                self.expr()
                self.expect("do")
                self.scoped_block()
                self.expect("end")
                return
            if v == "do":
                self.next()
                self.scoped_block()
                self.expect("end")
                return
            if v == "for":
                self.next()
                first = self.expect_name()
                if self.accept(":"):
                    self.skip_type()
                if self.accept("="):
                    self.expr()
                    self.expect(",")
                    self.expr()
                    if self.accept(","):
                        self.expr()
                    self.expect("do")
                    self.push()
                    self.declare(first.value, first.line)
                    self.block()
                    self.pop()
                    self.expect("end")
                    return
                names = [first]
                while self.accept(","):
                    names.append(self.expect_name())
                    if self.accept(":"):
                        self.skip_type()
                self.expect("in")
                self.explist()
                self.expect("do")
                self.push()
                for n in names:
                    self.declare(n.value, n.line)
                self.block()
                self.pop()
                self.expect("end")
                return
            if v == "repeat":
                self.next()
                self.push()
                self.block()
                self.expect("until")
                self.expr()  # until can see the block's locals
                self.pop()
                return
            if v == "break":
                self.next()
                return
            raise LuauSyntaxError(f"line {tok.line}: unexpected '{v}'")
        if tok.kind == "name" and tok.value == "continue":
            nxt = self.peek(1)
            if not (nxt.kind == "op" and nxt.value in ("(", ".", ":", "=", "[", ",", "+=", "-=")):
                self.next()
                return
        # expression statement: call or assignment
        start_line = tok.line
        target = self.suffixedexp(assign_ctx=True)
        if self.check("=") or self.check(","):
            targets = [target]
            while self.accept(","):
                targets.append(self.suffixedexp(assign_ctx=True))
            self.expect("=")
            values = self.explist()
            for idx, tg in enumerate(targets):
                self.assign_target(tg, values[idx] if idx < len(values) else None, top, start_line)
            return
        if self.peek().kind == "op" and self.peek().value in ("+=", "-=", "*=", "/=", "//=", "%=", "^=", "..="):
            self.next()
            self.expr()
            if target[0] == "name":
                self.use(target[1], start_line)
            return
        if not (target[0] == "call" or (target[0] == "path" and target[2])):
            raise LuauSyntaxError(f"line {start_line}: syntax error (expression is not a statement)")

    def assign_target(self, target, value, top, line):
        kind = target[0]
        if kind == "name":
            if not self.scope.find(target[1]) and target[1] not in GLOBALS:
                self.global_assign.append((target[1], line))
            elif self.scope.find(target[1]):
                self.scope.find(target[1]).used = True
        elif kind == "field" and target[1]:
            base, field = target[1], target[2]
            if base:
                self.top_level_exports.setdefault(base, set()).add(field)
                if value and value[0] == "table":
                    self.top_level_exports.setdefault(base + "." + field, set()).update(value[1])
        elif kind == "call":
            raise LuauSyntaxError(f"line {line}: cannot assign to a function call")

    def scoped_block(self):
        self.push()
        self.block()
        self.pop()

    def skip_type(self):
        # minimal: a type is a name (with dots / generics) or table / function type; this project barely uses them
        depth = 0
        while True:
            tok = self.peek()
            if tok.value in ("(", "{", "<") and tok.kind == "op":
                depth += 1
            elif tok.value in (")", "}", ">") and tok.kind == "op":
                if depth == 0:
                    return
                depth -= 1
            elif depth == 0 and (tok.value in (",", "=", ")") or tok.kind == "kw"):
                return
            self.next()

    def funcbody(self, line, method=False):
        self.push()
        if method:
            self.declare("self", line)
        self.expect("(")
        if not self.check(")"):
            while True:
                if self.accept("..."):
                    self.declare("...", line)
                    break
                n = self.expect_name()
                self.declare(n.value, n.line)
                if self.accept(":"):
                    self.skip_type()
                if not self.accept(","):
                    break
        self.expect(")")
        if self.accept(":"):
            self.skip_type()
        self.depth += 1
        self.block()
        self.depth -= 1
        self.expect("end")
        self.pop()

    def explist(self):
        exprs = [self.expr()]
        while self.accept(","):
            exprs.append(self.expr())
        return exprs

    def expr(self, limit=0):
        tok = self.peek()
        if (tok.kind == "kw" and tok.value == "not") or (tok.kind == "op" and tok.value in ("-", "#")):
            self.next()
            self.expr(self.UNARY_PRIORITY)
            left = ("other",)
        else:
            left = self.simpleexp()
        while True:
            tok = self.peek()
            op = tok.value if tok.kind in ("op", "kw") else None
            if op not in self.BINARY:
                break
            lp, rp = self.BINARY[op]
            if lp <= limit:
                break
            self.next()
            self.expr(rp)
            left = ("other",)
        return left

    def simpleexp(self):
        tok = self.peek()
        if tok.kind == "number":
            self.next()
            return ("number", tok.value)
        if tok.kind == "string":
            self.next()
            return ("string", tok.value)
        if tok.kind == "kw" and tok.value in ("nil", "true", "false"):
            self.next()
            return ("const", tok.value)
        if tok.kind == "op" and tok.value == "...":
            self.next()
            if not self.scope.find("..."):
                raise LuauSyntaxError(f"line {tok.line}: '...' outside a vararg function")
            return ("vararg",)
        if tok.kind == "kw" and tok.value == "function":
            self.next()
            self.funcbody(tok.line)
            return ("function",)
        if tok.kind == "kw" and tok.value == "if":
            # Luau if-expression
            self.next()
            self.expr()
            self.expect("then")
            self.expr()
            while self.accept("elseif"):
                self.expr()
                self.expect("then")
                self.expr()
            self.expect("else")
            self.expr()
            return ("other",)
        if tok.kind == "op" and tok.value == "{":
            return self.table()
        return self.suffixedexp()

    def table(self):
        self.expect("{")
        keys = set()
        while not self.check("}"):
            if self.check("["):
                self.next()
                self.expr()
                self.expect("]")
                self.expect("=")
                self.expr()
            elif self.peek().kind == "name" and self.peek(1).value == "=" and self.peek(1).kind == "op":
                keys.add(self.next().value)
                self.next()
                self.expr()
            else:
                self.expr()
            if not (self.accept(",") or self.accept(";")):
                break
        self.expect("}")
        return ("table", keys)

    def args(self):
        tok = self.peek()
        if tok.kind == "string":
            self.next()
            return [("string", tok.value)], tok
        if tok.value == "{" and tok.kind == "op":
            return [self.table()], tok
        self.expect("(")
        if self.check(")"):
            self.next()
            return [], tok
        exprs = self.explist()
        self.expect(")")
        return exprs, tok

    def suffixedexp(self, assign_ctx=False):
        tok = self.peek()
        chain = []  # dotted names from a root name
        path = None  # instance path resolution
        root_name = None
        if tok.kind == "name":
            self.next()
            root_name = tok.value
            sym = self.scope.find(tok.value)
            is_assign_root = assign_ctx and (self.peek().value in ("=", ",")) and self.peek().kind == "op"
            if not is_assign_root:
                self.use(tok.value, tok.line)
            elif sym:
                sym.used = True
            chain = [tok.value]
            if tok.value == "script":
                path = list(self.info["inst_path"])
            elif tok.value == "game":
                path = ["game"]
            elif sym and isinstance(sym.path, list):
                path = list(sym.path)
            result = ("name", tok.value)
        elif tok.value == "(" and tok.kind == "op":
            self.next()
            self.expr()
            self.expect(")")
            result = ("other",)
        else:
            raise LuauSyntaxError(f"line {tok.line}: unexpected '{tok.value}'")
        chain_open = True
        last_field = None
        while True:
            tok = self.peek()
            if tok.kind == "op" and tok.value == ".":
                self.next()
                name = self.expect_name()
                if chain_open:
                    chain.append(name.value)
                if path is not None:
                    if name.value == "Parent":
                        path = path[:-1] if len(path) > 1 else None
                    else:
                        path = path + [name.value]
                prev = result
                result = ("field", root_name if prev[0] == "name" else None, name.value)
                last_field = name.value
            elif tok.kind == "op" and tok.value == "[":
                self.next()
                self.expr()
                self.expect("]")
                chain_open = False
                path = None
                result = ("index",)
            elif tok.kind == "op" and tok.value == ":":
                self.next()
                method = self.expect_name()
                args, atok = self.args()
                chain_open = False
                if path is not None and method.value in ("WaitForChild", "FindFirstChild") and args and args[0][0] == "string":
                    path = path + [args[0][1]]
                elif path == ["game"] and method.value == "GetService" and args and args[0][0] == "string":
                    path = [args[0][1]]
                else:
                    path = None
                if method.value in ("GetAttribute", "GetAttributeChangedSignal") and args and args[0][0] == "string":
                    self.attr_reads.append((args[0][1], method.line))
                if method.value == "SetAttribute" and args and args[0][0] == "string":
                    self.attr_writes.append(args[0][1])
                result = ("call",)
            elif (tok.kind == "op" and tok.value in ("(", "{")) or tok.kind == "string":
                if tok.kind == "op" and tok.value == "(" and self.t[self.i - 1].line != tok.line:
                    # Lua ambiguity: call on a new line; Luau accepts it but it is usually a bug
                    self.info["warnings"].append(f"line {tok.line}: call arguments start on a new line (ambiguous syntax)")
                args, atok = self.args()
                joined = ".".join(chain) if chain_open else None
                if joined == "require" and args:
                    arg = args[0]
                    target = arg[1] if arg[0] == "path" else None
                    self.requires.append((target, tok.line))
                    if len(chain) >= 1:
                        self.chains.append((list(chain), tok.line))
                    result = ("require", target)
                    chain_open = False
                    path = None
                    continue
                if joined == "Remotes.Get" and args and args[0][0] == "string":
                    self.remote_names.append((args[0][1], tok.line))
                if joined == "string.format" and args and args[0][0] == "string":
                    fmt = args[0][1]
                    nargs = len(args) - 1
                    tail = args[-1][0] if len(args) > 1 else None
                    if tail in ("call", "vararg", "require"):
                        nargs = None
                    self.format_calls.append((fmt, nargs, tok.line))
                if chain_open and len(chain) >= 2:
                    self.chains.append((list(chain), tok.line))
                chain_open = False
                path = None
                result = ("call",)
            else:
                break
        if chain_open and len(chain) >= 2:
            self.chains.append((list(chain), self.t[self.i - 1].line))
        if path is not None:
            return ("path", path, result[0] == "call")
        return result


# ---------------------------------------------------------------------------
# Project model (Rojo layout)
# ---------------------------------------------------------------------------
MAPPINGS = [
    ("src/shared", ["ReplicatedStorage", "Shared"]),
    ("src/server", ["ServerScriptService", "Server"]),
    ("src/client", ["StarterPlayer", "StarterPlayerScripts", "Client"]),
    ("src/character", ["StarterPlayer", "StarterCharacterScripts"]),
]


def inst_path_for(rel):
    rel = rel.replace(os.sep, "/")
    for prefix, base in MAPPINGS:
        if rel.startswith(prefix + "/"):
            rest = rel[len(prefix) + 1:]
            parts = rest.split("/")
            name = parts[-1]
            stem = re.sub(r"(\.server|\.client)?\.luau$", "", name)
            if stem == "init":
                return base + parts[:-1]
            return base + parts[:-1] + [stem]
    return None


def collect_files():
    files = []
    for dirpath, _, names in os.walk(os.path.join(ROOT, "src")):
        for name in names:
            if name.endswith(".luau"):
                files.append(os.path.relpath(os.path.join(dirpath, name), ROOT))
    return sorted(files)


def main():
    show_warnings = "--warnings" in sys.argv
    files = collect_files()
    by_path = {}
    infos = {}
    errors = []
    warnings = []
    for rel in files:
        ip = inst_path_for(rel)
        by_path[tuple(ip)] = rel
    for rel in files:
        info = {"rel": rel, "inst_path": inst_path_for(rel), "warnings": []}
        src = open(os.path.join(ROOT, rel), encoding="utf-8").read()
        try:
            tokens = lex(src)
            parser = Parser(tokens, info)
            parser.parse_chunk()
        except LuauSyntaxError as e:
            errors.append(f"{rel}: SYNTAX {e}")
            continue
        info["parser"] = parser
        infos[rel] = info
        for w in info["warnings"]:
            warnings.append(f"{rel}: {w}")

    # Module exports
    exports = {}
    for rel, info in infos.items():
        p = info["parser"]
        name = p.returned_name
        exports[rel] = p.top_level_exports.get(name, set()) if name else None

    def module_for(path):
        if path is None:
            return None
        return by_path.get(tuple(path))

    services = {os.path.splitext(os.path.basename(f))[0]: f for f in files if f.startswith("src/server/Services/")}
    controllers = {os.path.splitext(os.path.basename(f))[0]: f for f in files if f.startswith("src/client/Controllers/")}

    remotes_src = open(os.path.join(ROOT, "src/shared/Remotes.luau"), encoding="utf-8").read()
    remote_names = set(re.findall(r'^\s*"(\w+)",', remotes_src, re.M))

    all_attr_writes = set()
    for info in infos.values():
        all_attr_writes.update(info["parser"].attr_writes)

    for rel, info in infos.items():
        p = info["parser"]
        for name, line in p.undefined:
            errors.append(f"{rel}:{line}: undefined variable '{name}'")
        for name, line in p.global_assign:
            errors.append(f"{rel}:{line}: assignment to global '{name}' (missing local?)")
        for target, line in p.requires:
            if target is None:
                continue  # dynamic require (e.g. FindFirstChild(name)) - checked at runtime
            if not module_for(target):
                errors.append(f"{rel}:{line}: require path does not resolve: {'.'.join(target)}")
        # members of required modules
        for chain, line in p.chains:
            root = chain[0]
            sym_target = p.module_locals.get(root)
            if sym_target and len(chain) >= 2:
                mod = module_for(sym_target)
                ex = exports.get(mod) if mod else None
                if ex is not None and chain[1] not in ex:
                    errors.append(f"{rel}:{line}: '{chain[1]}' is not exported by {mod} (accessed as {'.'.join(chain[:2])})")
            # registry calls: S.Service.Member / C.Controller.Member (any depth, e.g. ctx.C.Store.Get)
            for idx in range(len(chain) - 2):
                reg, mod_name, member = chain[idx], chain[idx + 1], chain[idx + 2]
                table = services if reg == "S" else controllers if reg == "C" else None
                if table and mod_name in table:
                    ex = exports.get(table[mod_name])
                    if ex is not None and member not in ex:
                        errors.append(f"{rel}:{line}: {reg}.{mod_name}.{member} does not exist")
        # well-known aliases used without require (UI modules get Kit / Interface through ctx)
        kit_rel = "src/client/UI/Kit.luau"
        kit_parser = infos.get(kit_rel, {}).get("parser")
        alias = {
            "Kit": exports.get(kit_rel),
            "T": kit_parser.top_level_exports.get("Kit.Theme") if kit_parser else None,
            "Interface": exports.get(controllers.get("Interface")),
        }
        for chain, line in p.chains:
            for idx in range(len(chain) - 1):
                head = chain[idx]
                if head in alias and alias[head] is not None and (idx == 0 or chain[idx - 1] == "ctx"):
                    if head in p.module_locals or (rel.endswith("/Kit.luau") and head == "Kit"):
                        continue
                    if chain[idx + 1] not in alias[head]:
                        errors.append(f"{rel}:{line}: '{chain[idx + 1]}' does not exist on {head}")
        for name, line in p.remote_names:
            if name not in remote_names:
                errors.append(f"{rel}:{line}: unknown remote '{name}'")
        for fmt, nargs, line in p.format_calls:
            specs = re.findall(r"%[-+ #0]*\d*(?:\.\d+)?([a-zA-Z%])", fmt)
            count = len([s for s in specs if s != "%"])
            if nargs is not None and nargs != count:
                errors.append(f"{rel}:{line}: string.format expects {count} argument(s), got {nargs}")
        for name, line in p.attr_reads:
            if name not in all_attr_writes:
                warnings.append(f"{rel}:{line}: attribute '{name}' is read but never set by this project's code")

    for e in errors:
        print("ERROR  " + e)
    if show_warnings:
        for w in warnings:
            print("WARN   " + w)
    print(f"\nChecked {len(files)} files: {len(errors)} error(s), {len(warnings)} warning(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
