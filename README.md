# Fatora

Aplicativo desenvolvido em **Flutter** para controlar e dividir contas de cartão de crédito entre várias pessoas.

O Fatora nasceu para resolver um problema real: quando familiares e amigos usam o seu cartão, fica difícil saber quanto cada um deve em cada fatura. O app registra quem comprou, em qual cartão e em quantas parcelas — e mostra, mês a mês, quanto cabe a cada pessoa.

## Funcionalidades

- **Configuração inicial** guiada para cadastrar o primeiro cartão, com nome, dia de fechamento e dia de vencimento da fatura
- **Registro de compras** informando quem usou o cartão, o valor, onde ou o que foi comprado e o cartão utilizado
- **Compras à vista, parceladas ou assinatura mensal**, com até 48 parcelas
- **Valor total ou valor da parcela**: informe do jeito que preferir que o app calcula o outro
- **Começar da parcela**: cadastre compras que já estão no meio do parcelamento
- **Sugestão automática de nomes** ao digitar quem usou o cartão, reaproveitando pessoas já cadastradas
- **Resumo das faturas** por mês, agrupado por cartão e por pessoa, com o total de cada um
- **Total por pessoas** no mês, somando os gastos de cada pessoa em todos os cartões
- **Navegação entre meses** para ver faturas passadas e futuras, respeitando o dia de fechamento de cada cartão (compras depois do fechamento caem na fatura seguinte), com o vencimento de cada fatura
- **Histórico de compras** com busca por texto e exclusão deslizando, com opção de desfazer
- **Gerenciamento de cartões**: adicionar, editar e excluir cartões (com desfazer), informando o dia de fechamento e o dia de vencimento da fatura
- **Backup dos dados** com exportação e importação por texto, para guardar ou transferir entre aparelhos
- **Persistência local** de compras e cartões no aparelho
- **Tema claro e escuro** seguindo o sistema, com Material 3

## Tecnologias

- [Flutter](https://flutter.dev) / Dart
- Material 3
- `shared_preferences` — persistência local de compras, cartões e backup
- `intl` — formatação de moeda e datas em pt-BR
- `flutter_localizations` — localização do app em português

## Como rodar

Pré-requisito: [Flutter SDK](https://docs.flutter.dev/get-started/install) instalado.

```bash
git clone https://github.com/obrunobsilva/fatora.git
cd fatora
flutter pub get
flutter run
```

## Autor

Desenvolvido por **Bruno Silva** — Flutter Developer | AI Engineer.

- Instagram: [@obrunobsilva](https://instagram.com/obrunobsilva)
- LinkedIn: [@obrunobsilva](https://www.linkedin.com/in/obrunobsilva)
