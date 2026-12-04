#!/bin/sh
# M2 gate (manual / Darwin arm64 pod): compile via toolchain/native-check.sh AND exercise a built
# craneq-witness binary on live JSONL round-trip and invalid-input exit-code checks (M2.1-d2).
set -eu

if [ "${CRANEQ_POD_GATE:-0}" != "1" ]; then
  echo "CRANEQ-SKELETON: M2 requires a native Darwin arm64 container pod (set CRANEQ_POD_GATE=1 and CRANEQ_WITNESS_BIN)" >&2
  exit 1
fi

cd "$(dirname "$0")/../.."

if [ -z "${CRANEQ_WITNESS_BIN:-}" ] || [ ! -x "$CRANEQ_WITNESS_BIN" ]; then
  echo "CRANEQ-SKELETON: M2.1-d2 requires CRANEQ_WITNESS_BIN pointing to a built executable craneq-witness binary" >&2
  exit 1
fi

# Allow negative self-tests to exercise only the live witness probe with CRANEQ_M2_WITNESS_ONLY=1.
if [ "${CRANEQ_M2_WITNESS_ONLY:-0}" != "1" ]; then
  sh toolchain/native-check.sh
fi

perl -Mstrict -Mwarnings -MIPC::Open3 -MSymbol=gensym -MJSON::PP -e '
my $bin = $ENV{CRANEQ_WITNESS_BIN};
my $json = JSON::PP->new->utf8(0);

sub run_witness {
    my ($args_ref, $stdin_text) = @_;
    my $err = gensym;
    my $pid = open3(my $in, my $out, $err, $bin, @$args_ref);
    if (defined $stdin_text) {
        print {$in} $stdin_text;
    }
    close $in;
    local $/;
    my $stdout = <$out> // "";
    my $stderr = <$err> // "";
    close $out;
    close $err;
    waitpid($pid, 0);
    my $rc = ($? & 127) ? (128 + ($? & 127)) : ($? >> 8);
    return ($rc, $stdout, $stderr);
}

my $req = "{\"schema\":\"graphula.witness/v1\",\"id\":\"m2\",\"rule\":\"us.irc.section1001.realized2024\","
        . "\"context\":{\"jurisdiction\":\"usFederal\",\"period\":\"calendarYear:2024\"},"
        . "\"params\":{\"amount_realized\":\"9999\",\"adjusted_basis\":\"10000\"},\"unit\":\"usd_cents\"}\n";
my ($rc1, $out1, $err1) = run_witness([], $req);
die "M2 witness valid-request probe failed (exit $rc1, stderr=$err1)\n" unless $rc1 == 0;
my $obj1 = eval { $json->decode($out1) };
die "M2 witness stdout is not valid JSON: $@ ($out1)\n" if $@;
die "M2 witness returned unexpected payload: $out1\n"
    unless ref($obj1) eq "HASH"
        && ($obj1->{schema} // "") eq "graphula.witness/v1"
        && ($obj1->{id} // "") eq "m2"
        && ($obj1->{rule} // "") eq "us.irc.section1001.realized2024"
        && ($obj1->{unit} // "") eq "usd_cents"
        && ($obj1->{source_revision} // "") eq "31ccc78a86544a02bb2db88c53459c819f6e75af"
        && ref($obj1->{outcome}) eq "HASH"
        && ($obj1->{outcome}{status} // "") eq "determined"
        && ($obj1->{outcome}{value} // "") eq "-1";

my ($rc2, $out2, $err2) = run_witness([], "{\"schema\":\"graphula.witness/v1\",\"id\":\"bad\",\"rule\":\"r\",\"unit\":\"usd\",\"extra\":1.5}\n");
die "M2 witness float-rejection probe must exit 1, got $rc2\n" unless $rc2 == 1;

my ($rc3, $out3, $err3) = run_witness(["--unexpected-arg"], "");
die "M2 witness unexpected-arg probe must exit 2, got $rc3\n" unless $rc3 == 2;

print "[m2] live craneq-witness round-trip, float-rejection (exit 1), and arg-check (exit 2) passed\n";
'

echo "M2: met"
