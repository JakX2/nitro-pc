import unittest

from audio_log_summary import summarize


def detail(t):
    return (f'audio: a block without its AX frame ({t:.3f} s): '
            'AI interrupt raised 50.2 ms ago, acknowledged 50.1 ms ago, '
            'last command list 55.0 ms ago; DSP control 0910, 0 mails to the CPU')


class AudioLog(unittest.TestCase):
    def test_missing_diagnostics(self):
        r = summarize(['unrelated game output'])
        self.assertEqual(r['counter_lower_bounds'], {
            'guest_ax_misses': 0, 'host_underruns': 0, 'host_drops': 0})
        self.assertIsNone(r['host_queue_ms'])
        self.assertEqual(r['configuration_markers'], [])

    def test_detailed_lines_not_double_counted(self):
        r = summarize(['audio: 1 blocks without a new AX frame',
                       detail(4), detail(8)])
        self.assertEqual(r['counter_lower_bounds']['guest_ax_misses'], 2)
        self.assertEqual(r['guest_ax_parsed_lines'], 2)
        self.assertEqual(r['guest_ax_last_s'], 8)
        self.assertEqual(r['dsp_control_counts'], {'0910': 2})
        self.assertEqual(r['ai_ack_age_ms']['mean'], 50.1)

    def test_sparse_cumulative_counters(self):
        r = summarize(['audio: 1 underruns', 'audio: 21 underruns',
                       'audio: 1 blocks dropped (the device is behind)',
                       'audio: 101 blocks dropped (the device is behind)',
                       'audio: 51 blocks without a new AX frame', detail(8)])
        self.assertEqual(r['counter_lower_bounds'], {
            'guest_ax_misses': 51, 'host_underruns': 21, 'host_drops': 101})

    def test_queue_and_configuration(self):
        r = summarize(['nitro audio: target 60 ms; AID guard off',
                       'audio: queue 10.0 ms (smoothed 20.0), speed 1.0050',
                       'audio: queue 30.0 ms (smoothed 22.0), speed 0.9950'])
        self.assertEqual(r['configuration_markers'], [{'target_ms': 60, 'aid_guard': 'off'}])
        self.assertEqual(r['host_queue_ms']['mean'], 20)
        self.assertEqual(r['host_smoothed_queue_ms']['median'], 21)
        self.assertEqual(r['host_speed_ratio']['mean'], 1)

    def test_incomplete_and_reset_warning(self):
        r = summarize(['audio: 21 underruns', 'audio: 1 underruns',
                       'audio: a block without its AX frame (truncated)'])
        self.assertEqual(r['counter_reset_warnings'], ['host_underruns'])
        self.assertEqual(r['counter_lower_bounds']['host_underruns'], 21)
        self.assertEqual(r['guest_ax_detailed_lines'], 1)
        self.assertEqual(r['guest_ax_parsed_lines'], 0)


if __name__ == '__main__':
    unittest.main()
