import 'package:flutter/material.dart';
import 'package:khudkibook/pages2/tm.dart';
import 'package:provider/provider.dart';
import 'package:velocity_x/velocity_x.dart';

class ChgTheme extends StatelessWidget {
  const ChgTheme({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeModel>(
      builder: (context, themeNotifier, child) {
        return Scaffold(
          appBar: AppBar(
            title: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.palette_outlined),
              title: 'Theme'.text.xl3.make(),
            ),
            actions: [
              IconButton(
                onPressed: () {
                  themeNotifier.isDark = !themeNotifier.isDark;
                },
                icon: Icon(
                  themeNotifier.isDark
                      ? Icons.nightlight
                      : Icons.wb_sunny,
                ),
              ),
            ],
          ),
          body: ListView(
            physics: const BouncingScrollPhysics(),
            children: [
              RadioGroup<int>(
                groupValue: themeNotifier.isDark ? 1 : 0,
                onChanged: (value) {
                  themeNotifier.isDark = value == 1;
                },
                child: Column(
                  children: [
                    RadioListTile<int>(
                      title: 'Light Theme'.text.xl4.make(),
                      value: 0,
                    ),
                    RadioListTile<int>(
                      title: 'Dark Theme'.text.xl4.make(),
                      value: 1,
                    ),
                  ],
                ),
              ),
            ],
          ).backgroundColor(context.cardColor),
        );
      },
    );
  }
}