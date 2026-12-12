import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import 'dart:ui';
import '/custom_code/widgets/index.dart' as custom_widgets;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'home_page_model.dart';
export 'home_page_model.dart';

class HomePageWidget extends StatefulWidget {
  const HomePageWidget({super.key});

  static String routeName = 'HomePage';
  static String routePath = '/homePage';

  @override
  State<HomePageWidget> createState() => _HomePageWidgetState();
}

class _HomePageWidgetState extends State<HomePageWidget> {
  late HomePageModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => HomePageModel());
  }

  @override
  void dispose() {
    _model.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: FlutterFlowTheme.of(context).primaryBackground,
        body: Column(
          mainAxisSize: MainAxisSize.max,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                height: double.infinity,
                child: custom_widgets.AeroLabSuiteWidget(
                  width: double.infinity,
                  height: double.infinity,
                  webViewUrl:
                      'https://c172-aerodynamic-web.vercel.app/?cfg=e30',
                  onPrivacyPolicyTap: () async {
                    await launchURL(
                        'https://doc-hosting.flycricket.io/aerofoil-3d-privacy-policy/4043a88e-40be-43e9-b4ef-50e6900bb520/privacy');
                  },
                  onTermsOfUseTap: () async {
                    await launchURL(
                        'https://doc-hosting.flycricket.io/aerofoil-3d-terms-of-use/ceb0927c-6f6b-4ab3-b7df-bac4b766f797/terms');
                  },
                  onContactUsTap: () async {
                    await launchURL('https://discord.com/invite/3jJkuQeKaz ');
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
