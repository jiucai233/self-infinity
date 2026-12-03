import 'package:flutter/material.dart';

/// Whether this device is used with fingers (phones and tablets, in the app or
/// a browser), where a target must be 48 px. A desktop with a mouse keeps the
/// smaller sizes it was drawn with.
bool fingerSized(BuildContext context) =>
    Theme.of(context).materialTapTargetSize == MaterialTapTargetSize.padded;

/// The least size of a target: 48 for a finger, [otherwise] for a mouse.
double targetSize(BuildContext context, [double otherwise = 0]) =>
    fingerSized(context) ? kMinInteractiveDimension : otherwise;
