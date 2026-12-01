
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';

#teste

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  try {
    await FirebaseMessaging.instance.requestPermission();
    await FirebaseMessaging.instance.getToken();
  } catch (_) {}

  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(),
      child: const AgendamentoApp(),
    ),
  );
}

class AppState extends ChangeNotifier {
  final FirebaseFirestore db = FirebaseFirestore.instance;

  String get uid {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Usuário não autenticado');
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> collection(String name) {
    return db.collection(name);
  }

  Stream<List<Map<String, dynamic>>> watch(String name) {
    return collection(name)
        .where('ownerId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return {'id': doc.id, ...doc.data()};
      }).toList();
    });
  }

  Future<void> save(
    String collectionName,
    Map<String, dynamic> data, [
    String? id,
  ]) async {
    data['ownerId'] = uid;
    data['updatedAt'] = DateTime.now().toIso8601String();

    if (id == null || id.isEmpty) {
      data['createdAt'] = DateTime.now().toIso8601String();
      await collection(collectionName).add(data);
    } else {
      await collection(collectionName).doc(id).update(data);
    }
  }

  Future<void> delete(String collectionName, String id) async {
    await collection(collectionName).doc(id).delete();
  }

  Future<void> updateStatus(String id, String status) async {
    await collection('appointments').doc(id).update({
      'status': status,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }
}

class AgendamentoApp extends StatelessWidget {
  const AgendamentoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Agendamento e Gestão',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
        ),
        useMaterial3: true,
      ),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          if (snapshot.data == null) {
            return const LoginScreen();
          }

          return const HomeScreen();
        },
      ),
    );
  }
}

// LOGIN E CADASTRO DE USUÁRIO

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final formKey = GlobalKey<FormState>();

  bool registering = false;
  bool loading = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!formKey.currentState!.validate()) return;

    setState(() => loading = true);

    try {
      final auth = FirebaseAuth.instance;

      if (registering) {
        await auth.createUserWithEmailAndPassword(
          email: emailController.text.trim(),
          password: passwordController.text,
        );
      } else {
        await auth.signInWithEmailAndPassword(
          email: emailController.text.trim(),
          password: passwordController.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Erro de autenticação')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível conectar')),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.calendar_month,
                    size: 70,
                    color: Color(0xFF2563EB),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    registering ? 'Criar conta' : 'Agendamento e Gestão',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 25),
                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'E-mail',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || !value.contains('@')) {
                        return 'Digite um e-mail válido';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 15),
                  TextFormField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Senha',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.length < 6) {
                        return 'A senha deve ter pelo menos 6 caracteres';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: loading ? null : submit,
                    child: loading
                        ? const CircularProgressIndicator()
                        : Text(registering ? 'Cadastrar' : 'Entrar'),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() => registering = !registering);
                    },
                    child: Text(
                      registering
                          ? 'Já tenho uma conta'
                          : 'Criar uma nova conta',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// TELA PRINCIPAL

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selectedIndex = 0;

  final titles = const [
    'Agenda',
    'Clientes',
    'Profissionais',
    'Serviços',
  ];

  @override
  Widget build(BuildContext context) {
    final pages = const [
      AppointmentsPage(),
      EntityPage(collectionName: 'clients'),
      EntityPage(collectionName: 'professionals'),
      EntityPage(collectionName: 'services'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[selectedIndex]),
        actions: [
          IconButton(
            tooltip: 'Sair',
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: pages[selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() => selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calendar_month),
            label: 'Agenda',
          ),
          NavigationDestination(
            icon: Icon(Icons.people),
            label: 'Clientes',
          ),
          NavigationDestination(
            icon: Icon(Icons.badge),
            label: 'Profissionais',
          ),
          NavigationDestination(
            icon: Icon(Icons.design_services),
            label: 'Serviços',
          ),
        ],
      ),
    );
  }
}

// CADASTROS: CLIENTES, PROFISSIONAIS E SERVIÇOS

class EntityPage extends StatelessWidget {
  const EntityPage({
    super.key,
    required this.collectionName,
  });

  final String collectionName;

  String get title {
    switch (collectionName) {
      case 'clients':
        return 'Cliente';
      case 'professionals':
        return 'Profissional';
      default:
        return 'Serviço';
    }
  }

  Future<void> edit(
    BuildContext context, [
    Map<String, dynamic>? item,
  ]) async {
    final nameController = TextEditingController(
      text: item?['name'] ?? '',
    );

    final field2Controller = TextEditingController(
      text: collectionName == 'services'
          ? '${item?['durationMinutes'] ?? 30}'
          : collectionName == 'professionals'
              ? item?['specialty'] ?? ''
              : item?['phone'] ?? '',
    );

    final field3Controller = TextEditingController(
      text: collectionName == 'services'
          ? '${item?['price'] ?? 0}'
          : collectionName == 'professionals'
              ? item?['phone'] ?? ''
              : item?['email'] ?? '',
    );

    final formKey = GlobalKey<FormState>();

    final field2Label = collectionName == 'services'
        ? 'Duração em minutos'
        : collectionName == 'professionals'
            ? 'Especialidade'
            : 'Telefone';

    final field3Label = collectionName == 'services'
        ? 'Preço'
        : collectionName == 'professionals'
            ? 'Telefone'
            : 'E-mail';

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(item == null ? 'Novo $title' : 'Editar $title'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Nome'),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Campo obrigatório';
                      }
                      return null;
                    },
                  ),
                  TextFormField(
                    controller: field2Controller,
                    decoration: InputDecoration(labelText: field2Label),
                  ),
                  TextFormField(
                    controller: field3Controller,
                    decoration: InputDecoration(labelText: field3Label),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );

    if (result == true && context.mounted) {
      final data = <String, dynamic>{
        'name': nameController.text.trim(),
      };

      if (collectionName == 'clients') {
        data['phone'] = field2Controller.text.trim();
        data['email'] = field3Controller.text.trim();
      } else if (collectionName == 'professionals') {
        data['specialty'] = field2Controller.text.trim();
        data['phone'] = field3Controller.text.trim();
      } else {
        data['durationMinutes'] =
            int.tryParse(field2Controller.text) ?? 30;
        data['price'] = double.tryParse(
              field3Controller.text.replaceAll(',', '.'),
            ) ??
            0.0;
      }

      try {
        await context.read<AppState>().save(
              collectionName,
              data,
              item?['id'],
            );
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao salvar: $e')),
          );
        }
      }
    }

    nameController.dispose();
    field2Controller.dispose();
    field3Controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: context.read<AppState>().watch(collectionName),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Erro: ${snapshot.error}'));
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final items = snapshot.data!;

          if (items.isEmpty) {
            return Center(
              child: Text('Nenhum cadastro de ${title.toLowerCase()}.'),
            );
          }

          return ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];

              String subtitle = '';

              if (collectionName == 'clients') {
                subtitle = item['phone'] ?? '';
              } else if (collectionName == 'professionals') {
                subtitle = item['specialty'] ?? '';
              } else {
                subtitle =
                    '${item['durationMinutes'] ?? 30} min • R\$ ${item['price'] ?? 0}';
              }

              return ListTile(
                title: Text(item['name'] ?? ''),
                subtitle: Text(subtitle),
                onTap: () => edit(context, item),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    try {
                      await context.read<AppState>().delete(
                            collectionName,
                            item['id'],
                          );
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Erro ao excluir: $e')),
                        );
                      }
                    }
                  },
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => edit(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

// AGENDA

class AppointmentsPage extends StatelessWidget {
  const AppointmentsPage({super.key});

  Future<void> createAppointment(BuildContext context) async {
    final state = context.read<AppState>();

    try {
      final clients = await state.watch('clients').first;
      final professionals = await state.watch('professionals').first;
      final services = await state.watch('services').first;

      if (!context.mounted) return;

      if (clients.isEmpty || professionals.isEmpty || services.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cadastre clientes, profissionais e serviços primeiro.',
            ),
          ),
        );
        return;
      }

      await showDialog<void>(
        context: context,
        builder: (_) => AppointmentDialog(
          clients: clients,
          professionals: professionals,
          services: services,
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: context.read<AppState>().watch('appointments'),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Erro: ${snapshot.error}'));
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final appointments = [...snapshot.data!];

          appointments.sort((a, b) {
            return (a['start'] ?? '')
                .toString()
                .compareTo((b['start'] ?? '').toString());
          });

          if (appointments.isEmpty) {
            return const Center(
              child: Text('Nenhum agendamento cadastrado.'),
            );
          }

          return ListView.builder(
            itemCount: appointments.length,
            itemBuilder: (context, index) {
              final item = appointments[index];

              final date = DateTime.tryParse(
                    item['start'] ?? '',
                  ) ??
                  DateTime.now();

              return Card(
                margin: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                child: ListTile(
                  title: Text(
                    '${item['clientName']} • ${item['serviceName']}',
                  ),
                  subtitle: Text(
                    '${DateFormat('dd/MM/yyyy HH:mm').format(date)}\n'
                    '${item['professionalName']} • ${item['status']}',
                  ),
                  isThreeLine: true,
                  trailing: PopupMenuButton<String>(
                    onSelected: (status) {
                      context.read<AppState>().updateStatus(
                            item['id'],
                            status,
                          );
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'Confirmado',
                        child: Text('Confirmar'),
                      ),
                      PopupMenuItem(
                        value: 'Concluído',
                        child: Text('Concluir'),
                      ),
                      PopupMenuItem(
                        value: 'Cancelado',
                        child: Text('Cancelar'),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => createAppointment(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

// FORMULÁRIO DE AGENDAMENTO

class AppointmentDialog extends StatefulWidget {
  const AppointmentDialog({
    super.key,
    required this.clients,
    required this.professionals,
    required this.services,
  });

  final List<Map<String, dynamic>> clients;
  final List<Map<String, dynamic>> professionals;
  final List<Map<String, dynamic>> services;

  @override
  State<AppointmentDialog> createState() => _AppointmentDialogState();
}

class _AppointmentDialogState extends State<AppointmentDialog> {
  String? clientId;
  String? professionalId;
  String? serviceId;

  DateTime date = DateTime.now();
  TimeOfDay time = TimeOfDay.now();

  bool loading = false;

  @override
  void initState() {
    super.initState();

    clientId = widget.clients.first['id'];
    professionalId = widget.professionals.first['id'];
    serviceId = widget.services.first['id'];
  }

  Future<void> saveAppointment() async {
    final client = widget.clients.firstWhere(
      (item) => item['id'] == clientId,
    );

    final professional = widget.professionals.firstWhere(
      (item) => item['id'] == professionalId,
    );

    final service = widget.services.firstWhere(
      (item) => item['id'] == serviceId,
    );

    final start = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );

    final duration =
        (service['durationMinutes'] as num?)?.toInt() ?? 30;

    final end = start.add(Duration(minutes: duration));

    setState(() => loading = true);

    try {
      final state = context.read<AppState>();
      final appointments = await state.watch('appointments').first;

      final conflict = appointments.any((appointment) {
        final appointmentStart = DateTime.tryParse(
              appointment['start'] ?? '',
            ) ??
            DateTime.now();

        final appointmentEnd = DateTime.tryParse(
              appointment['end'] ?? '',
            ) ??
            appointmentStart;

        return appointment['professionalId'] == professional['id'] &&
            appointment['status'] != 'Cancelado' &&
            start.isBefore(appointmentEnd) &&
            end.isAfter(appointmentStart);
      });

      if (conflict) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Esse profissional já possui um atendimento nesse horário.',
              ),
            ),
          );
        }
        return;
      }

      await state.save('appointments', {
        'clientId': client['id'],
        'clientName': client['name'],
        'professionalId': professional['id'],
        'professionalName': professional['name'],
        'serviceId': service['id'],
        'serviceName': service['name'],
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'status': 'Agendado',
      });

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao agendar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Novo agendamento'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: clientId,
                decoration: const InputDecoration(labelText: 'Cliente'),
                items: widget.clients.map((item) {
                  return DropdownMenuItem<String>(
                    value: item['id'],
                    child: Text(item['name'] ?? ''),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() => clientId = value);
                },
              ),
              DropdownButtonFormField<String>(
                value: professionalId,
                decoration: const InputDecoration(labelText: 'Profissional'),
                items: widget.professionals.map((item) {
                  return DropdownMenuItem<String>(
                    value: item['id'],
                    child: Text(item['name'] ?? ''),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() => professionalId = value);
                },
              ),
              DropdownButtonFormField<String>(
                value: serviceId,
                decoration: const InputDecoration(labelText: 'Serviço'),
                items: widget.services.map((item) {
                  return DropdownMenuItem<String>(
                    value: item['id'],
                    child: Text(item['name'] ?? ''),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() => serviceId = value);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(DateFormat('dd/MM/yyyy').format(date)),
                trailing: const Icon(Icons.calendar_month),
                onTap: () async {
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: date,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(
                      const Duration(days: 365),
                    ),
                  );

                  if (selected != null) {
                    setState(() => date = selected);
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(time.format(context)),
                trailing: const Icon(Icons.access_time),
                onTap: () async {
                  final selected = await showTimePicker(
                    context: context,
                    initialTime: time,
                  );

                  if (selected != null) {
                    setState(() => time = selected);
                  }
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: loading ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: loading ? null : saveAppointment,
          child: loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Agendar'),
        ),
      ],
    );
  }
}
