import 'package:flutter/material.dart';

const setupCurve = Cubic(.23, 1, .32, 1);
Duration setupTime(BuildContext context, [int ms = 200]) =>
    Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : ms);
